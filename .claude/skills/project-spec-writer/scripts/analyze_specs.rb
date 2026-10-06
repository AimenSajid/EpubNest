#!/usr/bin/env ruby
# frozen_string_literal: true

# Measures testing conventions in a Ruby project and prints JSON to stdout.
#
# Usage (from the repository root):
#   ruby analyze_specs.rb .                      # auto-detects spec/ or test/
#   ruby analyze_specs.rb spec engines/x/spec    # explicit spec roots
#
# Uses only the Ruby standard library. Counts are regex-based heuristics:
# good signals for "what does this team usually do", not exact parse results.

require "json"
require "set"
require "time"

RECENT_MONTHS = 12

# ---------------------------------------------------------------------------
# Patterns to count. Each key becomes a field in the output.
# ---------------------------------------------------------------------------
PATTERNS = {
  # Structure
  "rspec_describe_prefixed" => /^\s*RSpec\.describe\b/,
  "bare_top_level_describe" => /^describe\b/,
  "describe_instance_method" => /^\s*describe\s+['"]#/,
  "describe_class_method" => /^\s*describe\s+['"]\./,
  "context_when" => /^\s*context\s+['"]when\b/i,
  "context_with" => /^\s*context\s+['"]with\b/i,
  "context_without" => /^\s*context\s+['"]without\b/i,
  "context_if" => /^\s*context\s+['"]if\b/i,
  "context_other" => /^\s*context\s+['"](?!when\b|with\b|without\b|if\b)/i,
  "it_blocks" => /^\s*it\b/,
  "it_one_liner" => /^\s*it\s*\{/,
  "it_desc_should" => /^\s*it\s+['"]should\b/i,
  "it_desc_returns" => /^\s*it\s+['"]returns\b/i,
  "specify_blocks" => /^\s*specify\b/,

  # Setup
  "let" => /^\s*let\(/,
  "let_bang" => /^\s*let!\(/,
  "subject_named" => /^\s*subject\(:/,
  "subject_anonymous" => /^\s*subject\s*(\{|do\b)/,
  "before_each" => /^\s*before\s*(\{|do\b|\(:each\)|\(:example\))/,
  "before_all" => /^\s*before\s*\(:(all|context)\)/,
  "after_hooks" => /^\s*after\b/,
  "around_hooks" => /^\s*around\b/,

  # Expectations
  "expect_calls" => /\bexpect\s*[({]/,
  "is_expected" => /\bis_expected\b/,
  "old_should_syntax" => /\.should(_not)?\b/,
  "aggregate_failures" => /aggregate_failures/,
  "expect_change" => /\.to\s+change\b/,
  "expect_raise_error" => /raise_error\b/,

  # Test data
  "factory_create" => /\b(FactoryBot\.)?create\(\s*:/,
  "factory_build" => /\b(FactoryBot\.)?build\(\s*:/,
  "factory_build_stubbed" => /\b(FactoryBot\.)?build_stubbed\(\s*:/,
  "factory_create_list" => /\b(FactoryBot\.)?create_list\(/,
  "factory_attributes_for" => /\b(FactoryBot\.)?attributes_for\(/,
  "factorybot_prefix_used" => /\bFactoryBot\.(create|build|build_stubbed|create_list|attributes_for)\b/,
  "fixtures_declared" => /^\s*fixtures\s+:/,

  # Doubles and mocking
  "instance_double" => /\binstance_double\(/,
  "class_double" => /\bclass_double\(/,
  "object_double" => /\bobject_double\(/,
  "plain_double" => /\bdouble\(/,
  "spy" => /\b(instance_)?spy\(/,
  "allow_receive" => /\ballow\(.*\)\.to\s+receive\b/,
  "expect_receive" => /\bexpect\(.*\)\.to\s+receive\b/,
  "have_received" => /\bhave_received\b/,
  "any_instance_of" => /\b(allow|expect)_any_instance_of\b/,

  # Sharing
  "shared_examples" => /^\s*shared_examples(_for)?\b/,
  "it_behaves_like" => /\bit_behaves_like\b/,
  "include_examples" => /\binclude_examples\b/,
  "shared_context" => /^\s*shared_context\b/,
  "include_context" => /\binclude_context\b/,

  # Matchers and helpers
  "shoulda_validations" => /\bvalidate_(presence|uniqueness|length|numericality|inclusion)_of\b/,
  "shoulda_associations" => /\b(have_many|have_one|belong_to|have_and_belong_to_many)\b/,
  "http_status_symbol" => /have_http_status\(\s*:/,
  "http_status_number" => /have_http_status\(\s*\d/,
  "json_response_helper" => /\b(json_response|response_json|parsed_body|json_body)\b/,

  # External calls and time
  "webmock_stub_request" => /\bstub_request\(/,
  "vcr_cassette" => /VCR\.use_cassette|:vcr\b|vcr:\s*/,
  "travel_to" => /\btravel_to\b/,
  "freeze_time" => /\bfreeze_time\b/,
  "timecop" => /\bTimecop\./,

  # Metadata
  "type_metadata" => /type:\s*:\w+/,
  "focus_or_skip_left_in" => /\b(fit|fdescribe|fcontext|xit|xdescribe|xcontext)\b/
}.freeze

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def detect_roots(args)
  args = ["."] if args.empty?
  roots = []
  args.each do |arg|
    if File.directory?(File.join(arg, "spec")) || File.directory?(File.join(arg, "test"))
      roots << File.join(arg, "spec") if File.directory?(File.join(arg, "spec"))
      roots << File.join(arg, "test") if File.directory?(File.join(arg, "test"))
    elsif File.directory?(arg)
      roots << arg
    end
  end
  roots.map { |r| File.expand_path(r) }.uniq
end

def spec_files(roots)
  roots.flat_map do |root|
    Dir.glob(File.join(root, "**", "*_spec.rb")) + Dir.glob(File.join(root, "**", "*_test.rb"))
  end.uniq.sort
end

def git_available?
  system("git rev-parse --is-inside-work-tree > /dev/null 2>&1")
end

def recently_changed_files
  return Set.new unless git_available?

  output = `git log --since="#{RECENT_MONTHS} months ago" --name-only --format= 2>/dev/null`
  Set.new(output.lines.map { |l| File.expand_path(l.strip) }.reject(&:empty?))
end

def last_commit_times(files)
  return {} unless git_available?

  times = {}
  # One pass over history, newest first; first time a file appears is its latest commit.
  output = `git log --name-only --format="__TS__%ct" 2>/dev/null`
  current = nil
  output.each_line do |line|
    line = line.strip
    next if line.empty?

    if line.start_with?("__TS__")
      current = line.delete_prefix("__TS__").to_i
    else
      path = File.expand_path(line)
      times[path] ||= current
    end
  end
  files.to_h { |f| [f, times[f]] }
end

def spec_type_for(path, roots)
  root = roots.find { |r| path.start_with?(r + File::SEPARATOR) }
  rel = root ? path.delete_prefix(root + File::SEPARATOR) : File.basename(path)
  parts = rel.split(File::SEPARATOR)
  parts.length > 1 ? parts.first : "(root)"
end

def max_nesting(lines)
  # Standard Ruby style uses 2-space indentation, so a group opener's indent tells us its depth.
  lines.filter_map do |line|
    next unless line =~ /^(\s*)(RSpec\.)?(describe|context|shared_examples|shared_context)\b/

    (Regexp.last_match(1).length / 2) + 1
  end.max || 0
end

def count_patterns(file_lines)
  counts = Hash.new(0)
  file_lines.each do |line|
    next if line.lstrip.start_with?("#")

    PATTERNS.each { |name, regex| counts[name] += 1 if line.match?(regex) }
  end
  counts
end

def merge_counts!(into, from)
  from.each { |k, v| into[k] += v }
end

def ratio(a, b)
  total = a + b
  return nil if total.zero?

  (a.to_f / total).round(2)
end

def derived_ratios(c)
  {
    "let_bang_share_of_let" => ratio(c["let_bang"], c["let"]),
    "build_stubbed_share_of_factories" => ratio(c["factory_build_stubbed"], c["factory_create"] + c["factory_build"]),
    "create_share_of_factories" => ratio(c["factory_create"], c["factory_build"] + c["factory_build_stubbed"]),
    "verified_doubles_share" => ratio(c["instance_double"] + c["class_double"] + c["object_double"], c["plain_double"]),
    "is_expected_share" => ratio(c["is_expected"], c["expect_calls"]),
    "named_subject_share" => ratio(c["subject_named"], c["subject_anonymous"]),
    "context_when_share" => ratio(c["context_when"], c["context_with"] + c["context_without"] + c["context_if"] + c["context_other"]),
    "factorybot_prefix_share" => ratio(c["factorybot_prefix_used"],
                                       [c["factory_create"] + c["factory_build"] + c["factory_build_stubbed"] - c["factorybot_prefix_used"], 0].max),
    "expects_per_example" => c["it_blocks"].zero? ? nil : (c["expect_calls"] + c["is_expected"]).fdiv(c["it_blocks"]).round(2)
  }
end

def factory_info(base)
  dirs = %w[spec/factories test/factories].map { |d| File.join(base, d) }.select { |d| File.directory?(d) }
  files = dirs.flat_map { |d| Dir.glob(File.join(d, "**", "*.rb")) }
  text = files.map { |f| File.read(f, encoding: "UTF-8", invalid: :replace, undef: :replace) }.join("\n")
  {
    "directories" => dirs.map { |d| d.delete_prefix(base + "/") },
    "file_count" => files.length,
    "factory_definitions" => text.scan(/^\s*factory\s+:/).length,
    "trait_definitions" => text.scan(/^\s*trait\s+:/).length,
    "sequence_definitions" => text.scan(/^\s*sequence\b/).length,
    "uses_faker" => text.include?("Faker::")
  }
end

def lint_info(base)
  path = File.join(base, ".rubocop.yml")
  return { "rubocop_config" => false } unless File.exist?(path)

  text = File.read(path)
  {
    "rubocop_config" => true,
    "rubocop_rspec_enabled" => text.match?(/rubocop-rspec|RSpec\//),
    "rspec_cop_lines" => text.lines.grep(/^\s*RSpec\//).map(&:strip).first(60)
  }
end

def gemfile_info(base)
  path = File.join(base, "Gemfile")
  return {} unless File.exist?(path)

  text = File.read(path)
  %w[rspec-rails factory_bot_rails factory_bot shoulda-matchers faker webmock vcr timecop
     capybara selenium-webdriver cuprite database_cleaner simplecov rubocop-rspec minitest
     test-prof rspec-sidekiq pundit-matchers].to_h { |g| [g, text.match?(/['"]#{Regexp.escape(g)}['"]/)] }
end

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
base = File.expand_path(".")
roots = detect_roots(ARGV)
files = spec_files(roots)

if files.empty?
  puts JSON.pretty_generate({ "error" => "No *_spec.rb or *_test.rb files found", "searched" => roots })
  exit 0
end

recent = recently_changed_files
commit_times = last_commit_times(files)

all_counts = Hash.new(0)
recent_counts = Hash.new(0)
by_type = Hash.new { |h, k| h[k] = { "files" => 0, "recent_files" => 0, "lines" => 0 } }
nesting = []
candidates = Hash.new { |h, k| h[k] = [] }

files.each do |file|
  lines = File.readlines(file, encoding: "UTF-8", invalid: :replace, undef: :replace)
  counts = count_patterns(lines)
  merge_counts!(all_counts, counts)

  is_recent = recent.include?(file)
  merge_counts!(recent_counts, counts) if is_recent

  type = spec_type_for(file, roots)
  by_type[type]["files"] += 1
  by_type[type]["recent_files"] += 1 if is_recent
  by_type[type]["lines"] += lines.length
  nesting << max_nesting(lines)

  # Mid-sized files are the most useful exemplars: big enough to show style, small enough to read.
  if lines.length.between?(30, 250) && counts["it_blocks"] >= 3 && counts["focus_or_skip_left_in"].zero?
    candidates[type] << {
      "path" => file.delete_prefix(base + "/"),
      "lines" => lines.length,
      "last_commit" => commit_times[file] ? Time.at(commit_times[file]).utc.iso8601 : nil,
      "sort_key" => commit_times[file] || 0
    }
  end
end

exemplars = candidates.to_h do |type, list|
  top = list.sort_by { |c| -c["sort_key"] }.first(5).map { |c| c.reject { |k, _| k == "sort_key" } }
  [type, top]
end

support_dir = File.join(base, "spec", "support")
support_files = File.directory?(support_dir) ? Dir.glob(File.join(support_dir, "**", "*.rb")).map { |f| f.delete_prefix(base + "/") }.sort : []

framework =
  if files.any? { |f| f.end_with?("_spec.rb") }
    files.any? { |f| f.end_with?("_test.rb") } ? "rspec+minitest" : "rspec"
  else
    "minitest"
  end

result = {
  "generated_at" => Time.now.utc.iso8601,
  "framework" => framework,
  "spec_roots" => roots.map { |r| r.delete_prefix(base + "/") },
  "spec_file_count" => files.length,
  "recent_window_months" => RECENT_MONTHS,
  "recent_spec_file_count" => files.count { |f| recent.include?(f) },
  "git_available" => git_available?,
  "git_head" => git_available? ? `git rev-parse --short HEAD 2>/dev/null`.strip : nil,
  "files_by_type" => by_type.sort_by { |_, v| -v["files"] }.to_h,
  "counts_all" => all_counts.sort.to_h,
  "counts_recent" => recent_counts.sort.to_h,
  "ratios_all" => derived_ratios(all_counts),
  "ratios_recent" => recent_counts.empty? ? nil : derived_ratios(recent_counts),
  "nesting_depth" => {
    "max" => nesting.max,
    "median" => nesting.sort[nesting.length / 2]
  },
  "factories" => factory_info(base),
  "support_files" => support_files,
  "lint" => lint_info(base),
  "gems" => gemfile_info(base),
  "exemplar_candidates" => exemplars
}

puts JSON.pretty_generate(result)
