
lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'openstudio/buildingsync_measures/version'

Gem::Specification.new do |spec|
  spec.name          = 'buildingsync-measures'
  spec.version       = OpenStudio::BuildingsyncMeasures::VERSION
  spec.authors       = ['Jie Xiong', 'Katherine Fleming']
  spec.email         = ['jie.xiong@nlr.gov', 'katherine.fleming@nlr.gov']

  spec.summary       = 'OpenStudio measures for BuildingSync-driven energy model baselines'
  spec.description   = 'OpenStudio measures used by the BuildingSync-to-OpenStudio workflow (including BOSS ' \
                       'ASHRAE Standard 211 Level 2 baselines): neutral HVAC topology and modifier measures, ' \
                       'zone/object scope dispatchers, standards-based HVAC sizing and efficiency, and envelope, ' \
                       'infiltration, schedule, and sizing-run measures.'
  spec.homepage      = 'https://github.com/BuildingSync/buildingsync-measures-gem'
  spec.license       = 'Nonstandard'

  spec.metadata = {
    'homepage_uri' => spec.homepage,
    'source_code_uri' => "#{spec.homepage}/tree/v#{spec.version}",
    'documentation_uri' => "#{spec.homepage}/blob/v#{spec.version}/README.md",
    'changelog_uri' => "#{spec.homepage}/blob/v#{spec.version}/CHANGELOG.md",
    'bug_tracker_uri' => "#{spec.homepage}/issues"
  }

  # Package the library, the measure payloads, and the top-level documentation.
  # Local test outputs, test results, and developer-only files are excluded.
  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    excluded = %r{(^lib/measures/(test_results|test|staged)/|^lib/measures/\.rubocop|/tests/output/|\.DS_Store$)}
    top_level = ['README.md', 'CHANGELOG.md', 'LICENSE.md'].select { |f| File.file?(f) }
    payload = Dir.glob(['docs/**/*', 'lib/**/*'], File::FNM_DOTMATCH).select { |f| File.file?(f) }
    (top_level + payload.reject { |f| f.match?(excluded) }).sort
  end
  spec.bindir        = 'exe'
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  spec.required_ruby_version = '~> 3.2.2'

  spec.add_dependency 'bundler', '~> 2.4.10'
  spec.add_dependency 'openstudio-extension', '~> 0.9.4'
  spec.add_dependency 'openstudio-standards', '0.8.2'

  spec.add_development_dependency 'rubocop', '1.50'
  spec.add_development_dependency 'rubocop-checkstyle_formatter', '0.6.0'
  spec.add_development_dependency 'rubocop-performance', '1.20.0'
  spec.add_development_dependency 'simplecov', '0.22.0'
  spec.add_development_dependency 'rake', '~> 13.0'
  spec.add_development_dependency 'rspec', '~> 3.9'
  spec.add_development_dependency 'minitest', '~> 5.14'

end
