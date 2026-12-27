module Onyx::Live::Script
    extend self

    DIR = File.join(__dir__, "ps")

    def read_show
        build("show-data", "read-show")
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

    def page_releases(page:, cue:, last:)
        build("show-data", "edit", "page-releases", lines: [<<~PS])
            try { Update-Releases #{page} #{cue} #{last} $PSScriptRoot ($args -contains 'undo') }
            catch { Write-Host "$($_.Exception.Message). Nothing was changed" -ForegroundColor Red; exit 1 }
        PS
    end

    private

    def build(*names, lines: [])
        [*names.map { |name| File.read(File.join(DIR, "#{name}.ps1")) }, *lines, ""].join("\n")
    end
end
