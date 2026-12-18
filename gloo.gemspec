
lib = File.expand_path("../lib", __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require "gloo/app/info"

#
# The gem's files when there's no git repo to ask (see spec.files).
#
module GlooGemFiles

  #
  # Every file under the current folder that git would track: not in
  # a folder whose name starts with a dot, and not matched by .gitignore.
  #
  def self.on_disc
    patterns = ignore_patterns
    Dir.glob('**/*', File::FNM_DOTMATCH).select do |f|
      File.file?(f) &&
        f.split('/')[0...-1].none? { |d| d.start_with?('.') } &&
        patterns.none? { |p| ignored?(f, p) }
    end.sort
  end

  #
  # The patterns in .gitignore, without comments and blank lines.
  #
  def self.ignore_patterns
    return [] unless File.exist?('.gitignore')

    File.readlines('.gitignore').map(&:strip).reject { |l| l.empty? || l.start_with?('#') }
  end

  #
  # Does the .gitignore pattern match the file? Covers the forms gloo's
  # .gitignore uses: a name (matched against each part of the path), a
  # path from the top (/tmp/), and a path with a wildcard (test/x/*).
  # A pattern ending in / matches a folder and everything in it.
  #
  def self.ignored?(file, pattern)
    anchored = pattern.start_with?('/') || pattern.chomp('/').include?('/')
    pat = pattern.delete_prefix('/').chomp('/')
    flags = File::FNM_PATHNAME | File::FNM_DOTMATCH
    if anchored
      parts = file.split('/')
      return (1..parts.size).any? { |n| File.fnmatch(pat, parts.first(n).join('/'), flags) }
    end

    return file.split('/').any? { |part| File.fnmatch(pat, part, File::FNM_DOTMATCH) }
  end

end

Gem::Specification.new do |spec|
  spec.name          = 'gloo'
  spec.version       = Gloo::App::Info::VERSION
  spec.authors       = ['Eric Crane']
  spec.email         = ['eric.crane@mac.com']

  spec.summary       = %q{Gloo scripting language.  A scripting language built on ruby.}
  spec.description   = %q{A scripting languge to keep it all together.}
  spec.homepage      = "https://github.com/ecrane/gloo"
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 3.2'

  spec.metadata['documentation_uri'] = 'https://github.com/ecrane/gloo'

  # The files in the gem: those git knows about, leaving out the tests.
  # In a copy with no git repo (such as an export), the files on disc
  # instead, leaving out what .gitignore lists and any folder whose name
  # starts with a dot (.git, .bundle, editor and tool folders).
  root = File.expand_path('..', __FILE__)
  spec.files = Dir.chdir(root) do
    in_git = File.exist?('.git') &&
             system('git', 'rev-parse', '--is-inside-work-tree', out: File::NULL, err: File::NULL)
    files = in_git ? `git ls-files -z`.split("\x0") : GlooGemFiles.on_disc
    files.reject { |f| f.match(%r{^(test|spec|features)/}) }
  end

  spec.bindir        = 'exe'
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  spec.executables << 'o'
  spec.executables << 'gloo'

  # 
  # Development Dependencies
  # 
  spec.add_development_dependency 'bundler'
  spec.add_development_dependency 'minitest', '>= 5.14.2'
  # stub and Mock: not part of minitest since 6.0
  spec.add_development_dependency 'minitest-mock'
  spec.add_development_dependency "rake", '~> 13.0', '>= 13.0.1'
  spec.add_development_dependency 'concurrent-ruby', '~> 1.3.7'

  # Used by many objects
  spec.add_dependency "activesupport", '~> 8.1'

  # Standard library gems that Ruby 4 no longer loads by default under
  # Bundler: base64 for cipher, csrf token and string messages; logger
  # for the engine's log.
  spec.add_dependency 'base64'
  spec.add_dependency 'logger'

  # Used by date and time tools
  spec.add_dependency 'chronic', '~> 0.10', '>= 0.10.2'

  # Used by json tools
  spec.add_dependency 'json', '~> 2.1', '>= 2.1.0'

  # Used by cipher string tool
  spec.add_dependency 'openssl'

  # Used by password generation
  spec.add_dependency 'bcrypt', '~> 3.1.20'

  # Used by gloo system
  spec.add_dependency 'os', '~> 1.1', '>= 1.1.4'

  # 
  # App UI libs
  # 
  spec.add_dependency 'colorize', '~> 1.1.0', '>= 1.1.0'
  spec.add_dependency 'inquirer'
  # Pinned: lib/gloo/app/reline_hook.rb uses Reline internals.
  spec.add_dependency 'reline', '~> 0.7.0'
  spec.add_dependency 'terminal-table'

end
