#!/usr/bin/env ruby
# frozen_string_literal: true

require "bibtex"
require "digest"
require "fileutils"
require "rexml/text"
require "tempfile"

ROOT = File.expand_path("..", __dir__)
OUTPUT = File.join(ROOT, "assets", "img", "publication_preview")
TOPICS = {
  "quantum" => ["QUANTUM LEARNING", "#173349", "#78e0d2", :trajectory],
  "imaging" => ["COMPUTATIONAL IMAGING", "#293252", "#ffd39a", :field],
  "industrial" => ["INDUSTRIAL SIGNALS", "#193b37", "#bfdc78", :wave]
}.freeze
# The cover labels identify the paper's subject. Graphics are conceptual illustrations.
PAPERS = {
  "chen2026hamiltonian" => ["Quantum state|transfer", :trajectory],
  "yan2026quantum" => ["Stochastic|dynamics", :particles],
  "yan2025quantum" => ["Multimodal|fusion", :branches],
  "chen2025qinnqj" => ["Quantum|jumps", :steps],
  "yin2026repair" => ["Image|restoration", :tiles],
  "yin2026aosnet" => ["Spectral|super-resolution", :spectrum],
  "chen2026sensor" => ["Single-photon|imaging", :particles],
  "yao2024quantity" => ["Image-to-point|cloud registration", :field],
  "chen2018robust" => ["Photon-efficient|reconstruction", :tiles],
  "zhang2025xception" => ["Dermoscopic|image analysis", :field],
  "lang2026visual" => ["Visual-frequency|fusion", :spectrum],
  "liu2026wavelet" => ["Particle image|segmentation", :particles],
  "liu2026mask" => ["Masked|soft sensing", :tiles],
  "chen2026restt" => ["Tensor-based|soft sensing", :branches],
  "yang2025oscillation" => ["Oscillation|detection", :wave],
  "xu2025pid" => ["PID control|optimization", :steps],
  "gong2025root" => ["Oscillation|root causes", :branches],
  "zou2025softsensor" => ["Process quality|prediction", :wave],
  "zhang2025rul" => ["Remaining|useful life", :trajectory],
  "luo2025control" => ["Control loop|performance", :spectrum],
  "li2020efficient" => ["Federated|learning", :branches]
}.freeze

def escape(value)
  REXML::Text.normalize(value.to_s)
end

def point(x, y)
  format("%.2f,%.2f", x, y)
end

def motif(kind, random)
  case kind
  when :trajectory
    paths = (0..4).map do |index|
      offset = index * 17
      %(<path d="M17 #{43 + offset} C82 #{4 + offset}, 82 #{180 - offset}, 154 #{108 + offset/3} S216 #{96 + offset/2}, 251 130" opacity="#{0.4 + 0.12 * index}"/>)
    end
    paths.join + '<circle cx="251" cy="130" r="7" fill="currentColor" stroke="none"/>'
  when :particles
    Array.new(150) do
      x = random.rand(26.0..245.0)
      y = 133 + Math.sin(x / 38) * 36 + random.rand(-1.0..1.0) * (70 - x / 5)
      radius = random.rand(0.9..3.5)
      %(<circle cx="#{x.round(1)}" cy="#{y.round(1)}" r="#{radius.round(1)}" opacity="#{random.rand(0.25..0.85).round(2)}" fill="currentColor" stroke="none"/>)
    end.join
  when :branches
    [39, 87, 175, 223].map.with_index do |y, index|
      target = 50 + index * 54
      %(<path d="M26 #{y} C91 #{y}, 90 131, 135 131 S177 #{target}, 242 #{target}"/><circle cx="26" cy="#{y}" r="4" fill="currentColor"/><circle cx="242" cy="#{target}" r="4" fill="currentColor"/>)
    end.join + '<circle cx="135" cy="131" r="13" fill="currentColor" stroke="none"/>'
  when :steps
    increments = Array.new(5) { random.rand(17..47) }
    points = increments.map { |step| "h32 v-#{step} h12" }.join(" ")
    %(<path d="M22 221 #{points}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/><path d="M22 210 #{points}" opacity=".32"/>)
  when :tiles
    (0...72).map do |index|
      x = index % 9
      y = index / 9
      intensity = (Math.sin(x * 0.48 + y * 0.54) + 1) / 2
      opacity = 0.12 + 0.68 * (intensity * (x / 8.0) + random.rand * (1 - x / 8.0))
      %(<rect x="#{24 + x * 25}" y="#{29 + y * 26}" width="20" height="20" rx="3" opacity="#{opacity.round(2)}" fill="currentColor" stroke="none"/>)
    end.join
  when :spectrum
    (0...24).map do |index|
      x = 18 + index * 10
      height = 20 + 104 * Math.exp(-((index - 7) / 3.4)**2) + 76 * Math.exp(-((index - 17) / 2.5)**2) + random.rand(12)
      %(<rect x="#{x}" y="#{179 - height.round}" width="6" height="#{height.round}" rx="3" opacity=".8" fill="currentColor" stroke="none"/>)
    end.join + '<path d="M18 199 C47 196 62 222 93 201 S139 177 159 201 S212 218 254 191" stroke-width="2"/>'
  when :field
    (1..9).map do |index|
      radius = index * 11
      %(<ellipse cx="135" cy="130" rx="#{radius}" ry="#{radius * 0.68}" transform="rotate(#{-30 + index * 12} 135 130)" opacity="#{1 - index * 0.07}"/>)
    end.join + '<circle cx="135" cy="130" r="6" fill="currentColor" stroke="none"/>'
  when :wave
    phase = random.rand * Math::PI
    (0..4).map do |layer|
      points = (0..90).map do |index|
        x = 18 + index * 2.6
        angle = index * 0.135 + phase + layer * 0.5
        y = 81 + layer * 24 + Math.sin(angle) * (13 + index * 0.18)
        point(x, y)
      end
      %(<polyline points="#{points.join(' ')}" opacity="#{1 - layer * 0.13}"/>)
    end.join
  end
end

def cover(entry)
  topic = entry[:topic].to_s
  label, panel, accent, default_motif = TOPICS.fetch(topic)
  title, kind = PAPERS.fetch(entry.key.to_s, [nil, default_motif])
  title ||= { "quantum" => "Quantum|learning", "imaging" => "Computational|imaging", "industrial" => "Industrial|signals" }.fetch(topic)
  title_text = title.split("|").each_with_index.map do |line, index|
    %(<text x="32" y="#{162 + index * 40}" class="cover-title">#{escape(line)}</text>)
  end.join
  random = Random.new(Digest::SHA256.hexdigest(entry.key.to_s)[0, 8].to_i(16))

  <<~SVG
    <svg xmlns="http://www.w3.org/2000/svg" width="640" height="360" viewBox="0 0 640 360">
      <defs>
        <pattern id="grid" width="23" height="23" patternUnits="userSpaceOnUse">
          <path d="M23 0H0V23" fill="none" stroke="#fff" stroke-opacity=".13"/>
        </pattern>
      </defs>
      <style>
        .cover-title { font: bold 27px Georgia, serif; fill: #152d3a; }
        .cover-label { font: bold 12px Arial, sans-serif; letter-spacing: 1.2px; fill: #365563; }
      </style>
      <rect width="640" height="360" fill="#f6f5ef"/>
      <rect x="316" y="18" width="306" height="324" rx="12" fill="#{panel}"/>
      <rect x="334" y="40" width="270" height="280" rx="5" fill="url(#grid)"/>
      <path d="M334 180H604 M469 40V320" fill="none" stroke="#fff" stroke-opacity=".23" stroke-dasharray="4 6"/>
      <g transform="translate(334 51)" color="#{accent}" stroke="#{accent}" stroke-width="2.3" fill="none">
        #{motif(kind, random)}
      </g>
      <circle cx="36" cy="51" r="4" fill="#{panel}"/>
      <text x="48" y="55" class="cover-label">#{escape(label)}</text>
      <line x1="32" y1="77" x2="280" y2="77" stroke="#cbd5d4"/>
      #{title_text}
      <line x1="32" y1="280" x2="280" y2="280" stroke="#cbd5d4"/>
      <text x="32" y="308" class="cover-label">#{escape(entry[:year])}</text>
    </svg>
  SVG
end

FileUtils.mkdir_p(OUTPUT)
BibTeX.open(File.join(ROOT, "_bibliography", "papers.bib")).each do |entry|
  key = entry.key.to_s
  preview = entry[:preview]&.to_s
  next if preview && preview != "#{key}.png"

  Tempfile.create(["paper-cover-", ".svg"]) do |file|
    file.write(cover(entry))
    file.flush
    output = File.join(OUTPUT, "#{key}.png")
    abort "Could not render #{key}" unless system("magick", "-background", "none", file.path, output)
    puts output
  end
end
