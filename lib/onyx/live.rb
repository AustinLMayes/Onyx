require "fileutils"
require "json"

# The runner has one method, run(powershell), which returns what it printed on the lighting PC.
# Given a block it yields each line as it comes instead
class Onyx::Live
    class Error < RuntimeError; end
    class Mismatch < StandardError; end

    def initialize(runner)
        @runner = runner
    end

    def show
        Show.parse(@runner.run(Script.read_show))
    end

    def cuelists
        Cuelist.parse(@runner.run(Script.read_cuelists))
    end

    def watch
        @runner.run(Script.watch_cuelists) { |line| yield line unless line.strip.empty? }
    end

    def write(edit, dir:)
        path = save_snapshot(edit, dir)
        yield path if block_given?
        edit.stages.each do |lines, check|
            @runner.run(Script.edit(lines))
            read_back(&check)
        end
        read_back { |live| edit.verify(live) }
        path
    end

    def save_snapshot(edit, dir)
        undo = Script.edit(edit.undo_lines)
        FileUtils.mkdir_p(dir)
        path = File.join(dir, "page#{edit.page}-#{Time.now.strftime("%Y-%m-%d-%H%M%S")}.json")
        File.write(path, JSON.pretty_generate(edit.snapshot))
        File.write(self.class.undo_script(path), undo)
        path
    end

    def self.undo_script(path)
        path.sub(/json\z/, "ps1")
    end

    private

    def read_back(tries = 5)
        yield show
    rescue Mismatch
        raise if (tries -= 1).zero?
        sleep 1
        retry
    end
end

require_relative "live/cuelist"
require_relative "live/desktop"
require_relative "live/edit"
require_relative "live/icon"
require_relative "live/manager"
require_relative "live/script"
require_relative "live/show"
