gem "minitest", "< 6"
ENV["MT_NO_PLUGINS"] = "1"
$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "minitest/autorun"
require "minitest/mock"
require "json"
require "stringio"
require "tmpdir"
require "onyx"

module Fixtures
    def fixture(name)
        File.read(File.join(__dir__, "fixtures", name))
    end
end
