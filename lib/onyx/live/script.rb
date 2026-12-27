module Onyx::Live::Script
    extend self

    DIR = File.join(__dir__, "ps")

    def read_show
        build("read-show")
    end

    def read_cuelists
        build("shared-memory", "read-cuelists")
    end

    def watch_cuelists
        build("shared-memory", "watch-cuelists")
    end

    def edit(lines)
        build("edit", lines: lines)
    end

    private

    def build(*names, lines: [])
        [*names.map { |name| File.read(File.join(DIR, "#{name}.ps1")) }, *lines, ""].join("\n")
    end
end
