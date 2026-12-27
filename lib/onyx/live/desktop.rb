# Points each slot's release at the slot before it, or puts them back, from the lighting PC's desktop with nothing installed
class Onyx::Live::Desktop
    SCRIPT = "releases.ps1"

    def initialize(page:, cue:, last:)
        @page = page
        @script = Onyx::Live::Script.page_releases(page: page, cue: cue, last: last)
    end

    def files
        {
            "Fix Page #{@page} Releases.cmd" => launcher,
            "Undo Page #{@page} Fix.cmd" => launcher(" undo"),
            "#{folder}/#{SCRIPT}" => @script
        }
    end

    def save(dir)
        FileUtils.mkdir_p(File.join(dir, folder))
        files.map { |name, text| File.join(dir, name).tap { |path| File.binwrite(path, text) } }
    end

    private

    def folder
        "Page #{@page} Files"
    end

    def launcher(mode = "")
        "@echo off\r\npowershell -NoProfile -ExecutionPolicy Bypass -File \"%~dp0#{folder}\\#{SCRIPT}\"#{mode}\r\npause\r\n"
    end
end
