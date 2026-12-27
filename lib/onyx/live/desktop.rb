# Points each slot's release at the slot before it, or puts them back, from the lighting PC's desktop with nothing installed
class Onyx::Live::Desktop
    SCRIPT = "releases.ps1"
    FIX_COLOR = [255, 176, 32]
    UNDO_COLOR = [88, 166, 255]

    def initialize(page:, cue:, last:)
        @page = page
        @script = Onyx::Live::Script.page_releases(page: page, cue: cue, last: last)
    end

    def files
        {
            "#{fix}.cmd" => launcher,
            "#{undo}.cmd" => launcher(" undo"),
            "#{folder}/#{SCRIPT}" => @script,
            "#{folder}/fix.ico" => Onyx::Live::Icon.build(FIX_COLOR),
            "#{folder}/undo.ico" => Onyx::Live::Icon.build(UNDO_COLOR)
        }
    end

    # Run this from the lighting PC's desktop session once the files are there. Over SSH the hotkeys don't work until the next login
    def shortcuts
        Onyx::Live::Script.shortcuts([[fix, "#{folder}\\fix.ico", "F"], [undo, "#{folder}\\undo.ico", "U"]])
    end

    def save(dir)
        FileUtils.mkdir_p(File.join(dir, folder))
        files.map { |name, text| File.join(dir, name).tap { |path| File.binwrite(path, text) } }
    end

    private

    def fix
        "Fix Page #{@page} Releases"
    end

    def undo
        "Undo Page #{@page} Fix"
    end

    def folder
        "Page #{@page} Files"
    end

    def launcher(mode = "")
        "@echo off\r\npowershell -NoProfile -ExecutionPolicy Bypass -File \"%~dp0#{folder}\\#{SCRIPT}\"#{mode}\r\npause\r\n"
    end
end
