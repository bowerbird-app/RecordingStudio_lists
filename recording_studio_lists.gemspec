# frozen_string_literal: true

require_relative "lib/recording_studio_lists/version"

Gem::Specification.new do |spec|
  spec.name        = "recording_studio_lists"
  spec.version     = RecordingStudioLists::VERSION
  spec.authors     = ["Bowerbird"]
  spec.homepage    = "https://github.com/bowerbird-app/RecordingStudio_lists"
  spec.summary     = "Named lists of recordings for Recording Studio"
  spec.description = "List and list item recordables, a Ruby API, and screens " \
                     "for creating and editing lists and for adding or removing members."
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/bowerbird-app/RecordingStudio_lists"
  spec.metadata["changelog_uri"] = "https://github.com/bowerbird-app/RecordingStudio_lists/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,lib}/**/*", "MIT-LICENSE", "Rakefile", "README.md"].reject do |path|
      path == ".cursor" || path.start_with?(".cursor/")
    end
  end

  spec.add_dependency "flat_pack", ">= 0.2.27"
  spec.add_dependency "rails", "~> 8.1.0"
  spec.add_dependency "recording_studio", ">= 7.0", "< 8.0"
  spec.add_dependency "recording_studio_accessible", ">= 0.44.0", "< 1.0"
  spec.add_dependency "recording_studio_mcp_ui", ">= 0.15.2"
  spec.add_dependency "recording_studio_orderable", ">= 0.10.0", "< 1.0"
end
