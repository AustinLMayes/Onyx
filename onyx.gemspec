Gem::Specification.new do |s|
    s.name        = "onyx"
    s.version     = "1.1"
    s.platform    = Gem::Platform::RUBY
    s.authors     = ["Austin Mayes"]
    s.summary     = "API for working with Onyx showfiles and the live show"
  
    s.required_rubygems_version = ">= 1.3.6"
  
    s.files        = Dir["{lib}/**/*.{rb,ps1}", "LICENSE", "*.md"]
    s.require_path = 'lib'
  end