module Onyx::Live::Script
    extend self

    DIR = File.join(__dir__, "ps")

    def read_show
        build("setup", "show-data", "read-show")
    end

    def read_cuelists
        build("setup", "shared-memory", "read-cuelists")
    end

    def watch_cuelists
        build("setup", "shared-memory", "watch-cuelists")
    end

    def edit(lines)
        build("setup", "set-macro", "buttons", lines: lines)
    end

    def page_releases(page:, cue:, last:)
        build("page-releases-header", "setup", "show-data", "set-macro", "front-window", "page-releases", lines: [<<~PS])
            # #{page} is the playback page.
            # #{cue} is cue #{cue / 10000.0}, SEGMENT CONFIG, the cue in each slot that holds its releases. Onyx stores cue numbers x10000.
            # #{last} is the slot to skip. It's POWER DOWN, which sits in the corner and isn't part of the running order.
            try { Update-Releases #{page} #{cue} #{last} $PSScriptRoot ($args -contains 'undo') }
            catch { Write-Host "$($_.Exception.Message). Nothing was changed" -ForegroundColor Red; exit 1 }
        PS
    end

    def shortcuts(shortcuts)
        build("setup", "shortcuts", lines: shortcuts.map { |args| "Set-Shortcut #{args.map { |arg| "'#{arg}'" }.join(" ")}" })
    end

    private

    def build(*names, lines: [])
        [*names.map { |name| File.read(File.join(DIR, "#{name}.ps1")) }, *lines, ""].join("\n")
    end
end
