require_relative "test_helper"
require "open3"

class DesktopTest < Minitest::Test
    include Fixtures

    parallelize_me!

    IMAGE = "mcr.microsoft.com/dotnet/sdk:9.0"
    ROOT = Dir.mktmpdir
    STARTING = Mutex.new
    Minitest.after_run do
        system("podman", "rm", "-f", "-t", "0", @@container, out: File::NULL) if class_variable_defined?(:@@container) && @@container
        FileUtils.remove_entry(ROOT)
    end

    FIXED = {
        227 => %w[73], 126 => %w[352], 214 => %w[41], 235 => %w[339], 216 => %w[360], 132 => %w[341], 141 => %w[72]
    }

    def setup
        @dir = Dir.mktmpdir(nil, ROOT)
        @before = JSON.parse(fixture("page6-2026-12-27-by-hand.json"))
        save(@before)
        File.write("#{@dir}/releases.ps1", desktop.files["Page 6 Files/releases.ps1"].sub(/\A.*(?=^\$Release = )/m, fixture("fake-pc.ps1")))
    end

    def desktop
        Onyx::Live::Desktop.new(page: 6, cue: 200, last: 20)
    end

    def save(data)
        @show = data
    end

    def live
        Onyx::Live::Show.new(@show)
    end

    def releases(show)
        show.rows(6).except(20).values.to_h { |id| [show.number(id).to_i, show.macros(id, 200).grep(/RELEASE/).map { |line| line[/\d+/] }] }
    end

    def snapshots
        Dir.children(@dir).grep(/page6-.*json/).sort
    end

    def powershell(*args)
        return Open3.capture2e("pwsh", "-NoProfile", *args) if system("which", "pwsh", out: File::NULL)
        skip "Needs pwsh or podman" unless system("which", "podman", out: File::NULL)
        STARTING.synchronize { @@container ||= Open3.capture2("podman", "run", "-d", "--rm", "-v", "#{ROOT}:#{ROOT}", IMAGE, "sleep", "600").first.strip }
        Open3.capture2e("podman", "exec", @@container, "pwsh", "-NoProfile", *args)
    end

    # Every run gets new file names, podman on a Mac serves old contents for a file that's written over
    def run_tool(answer = "n", *args, **fake)
        run = "#{@dir}/run#{@runs = @runs.to_i + 1}"
        File.write("#{run}.json", JSON.generate({ answer: answer, running: true, edited_on_read: 0, lost_on_read: 0, ignores: 0, throws: 0, show: @show }.merge(fake)))
        out, status = powershell("-File", "#{@dir}/releases.ps1", run, *args)
        save(JSON.parse(File.read("#{run}-after.json"))) if File.exist?("#{run}-after.json")
        [out.gsub(/\e\[[\d;]*m/, ""), status.success?]
    end

    def test_only_a_yes_changes_anything
        ["n", "", nil, "yikes"].each do |answer|
            out, ok = run_tool(answer)
            assert ok, out
            assert_match(/x3   227 Yellow\/Blue\n +release COLOR - Prelim Brand -> COLOR - 1 MIN Brand\n/, out)
            assert_match(/x9   141 COLOR - Prayer Blue\n +release 134 \(deleted\), COLOR - Sermon Series -> COLOR - Sermon Series\n/, out)
            assert_match(/Apply\? Y\/N\nNothing was changed/, out)
            refute_match(/SENT/, out)
        end
        assert_empty snapshots
        assert_equal @before, live.data
    end

    def test_a_yes_fixes_every_slot_and_undo_puts_it_back
        out, ok = run_tool("y")
        assert ok, out
        assert_match(/Done, every slot matches\nSave the show in Onyx/, out)
        assert_equal FIXED, releases(live).slice(*FIXED.keys)
        assert_equal 7, out.scan("SENT").size
        was = Onyx::Live::Show.new(@before)
        was.rows(6).each_value { |id| assert_equal was.macros(id, 200).grep_v(/RELEASE/), live.macros(id, 200).grep_v(/RELEASE/) if was.cue?(id, 200) }
        assert_match(/Nothing to change/, run_tool("y").first)

        saved = JSON.parse(File.read("#{@dir}/#{snapshots.first}"))
        restore = Onyx::Live::Edit.restore(live, saved)
        assert_equal [was.rows(6), was.macros(352, 200)], [restore.rows, restore.changed_macros[[352, 200]]]

        assert_match(/Nothing was changed/, run_tool("n", "undo").first)
        assert_equal FIXED, releases(live).slice(*FIXED.keys)
        out, ok = run_tool("y", "undo")
        assert ok, out
        assert_equal releases(was), releases(live)
        assert_match(/Nothing to change/, run_tool("y", "undo").first)
    end

    def test_undo_leaves_a_speed_picked_since_alone
        run_tool("y")
        data = live.data
        data["CueValuesV3"].find { |cue| cue.values_at("CueListId", "CueId") == [41, 200] }["MacroData"].sub!("TRIGGER IntList 53", "TRIGGER IntList 54")
        save(data)
        run_tool("y", "undo")
        assert_equal ["TRIGGER IntList 54", "RELEASE IntList 73"], live.macros(41, 200)
    end

    def test_undo_refuses_what_it_does_not_fit
        assert_match(/nothing to undo.*Nothing was changed/, run_tool("y", "undo").first)
        run_tool("y")
        fixed = live.data
        moved = Marshal.load(Marshal.dump(fixed))
        moved["MatrixV2"].reject! { |row| row.values_at("MatrixPage", "MatrixPosX") == [6, 5] }
        { moved => /slots changed since the snapshot/, fixed.merge("show" => "Easter") => /The snapshot is of GPC V3, not Easter/ }.each do |data, message|
            save(data)
            out, ok = run_tool("y", "undo")
            refute ok
            assert_match message, out
            refute_match(/SENT/, out)
        end
    end

    def test_leaves_the_first_slot_alone
        prex = @before["CueValuesV3"].find { |cue| cue.values_at("CueListId", "CueId") == [68, 200] }
        prex["MacroData"] += "\nRELEASE IntList 41\nRELEASE IntList 72"
        was = prex["MacroData"].lines(chomp: true)
        save(@before)
        out, ok = run_tool("y")
        assert ok, out
        assert_match(/x1   122 COLOR - PreX Brand\n +left alone\nx2 /, out)
        refute_match(/SENT 68 /, out)
        assert_equal was, live.macros(68, 200)
        assert_equal FIXED, releases(live).slice(*FIXED.keys)
        assert_equal ["73"], releases(live)[227]
        run_tool("y", "undo")
        assert_equal was, live.macros(68, 200)
    end

    def test_says_which_slot_did_not_take
        out, ok = run_tool("y", ignores: 352)
        refute ok
        assert_match(/FAILED\. The page may be half changed\n  x3 Yellow\/Blue has .*, expected .*RELEASE IntList 73\nRun Undo Page 6 Fix/, out)
        refute_match(/Done/, out)
    end

    def test_says_so_when_onyx_refuses_or_goes_away
        assert_match(/FAILED.*\n  Onyx refused a change: RPC server is unavailable\n  x4 COLOR - Prelim Brand has/, run_tool("y", throws: 41).first)
        save(@before)
        out, ok = run_tool("y", lost_on_read: 2)
        refute ok
        assert_match(/FAILED.*\n  Couldn't read the page back: Onyx isn't running/, out)
    end

    def test_sends_nothing_when_the_page_changed_while_it_waited
        out, ok = run_tool("y", edited_on_read: 2)
        refute ok
        assert_match(/Page 6 changed while this waited\. Run it again\. Nothing was changed/, out)
        refute_match(/SENT/, out)
        assert_empty snapshots
    end

    def test_stops_when_there_is_nothing_to_fix
        out, ok = run_tool("y", running: false)
        refute ok
        assert_match(/Onyx isn't running/, out)
        save(@before.merge("MatrixV2" => @before["MatrixV2"].reject { |row| row["MatrixPage"] == 6 }))
        assert_match(/Page 6 of GPC V3 is missing/, run_tool("y").first)
        assert_empty snapshots
    end

    def test_sends_nothing_when_a_macro_could_not_be_put_back
        @before["CueValuesV3"].find { |cue| cue.values_at("CueListId", "CueId") == [41, 200] }["MacroData"] = "MIDI 'x'\nRELEASE IntList 73"
        save(@before)
        out, = run_tool("y")
        assert_match(/COLOR - Prelim Brand has a macro this can't write safely/, out)
        refute_match(/SENT/, out)
    end

    def test_the_real_scripts_parse
        desktop.save(@dir)
        File.write("#{@dir}/shortcuts.ps1", desktop.shortcuts)
        ["Page 6 Files/releases.ps1", "shortcuts.ps1"].each do |script|
            out, = powershell("-Command", "$e = $null; [void][Management.Automation.Language.Parser]::ParseFile('#{@dir}/#{script}', [ref]$null, [ref]$e); \"errors: $($e.Count) $e\"")
            assert_match(/errors: 0/, out)
        end
    end

    def test_saves_two_launchers_the_script_and_icons
        assert_equal ["Fix Page 6 Releases.cmd", "Undo Page 6 Fix.cmd", "Page 6 Files/releases.ps1", "Page 6 Files/fix.ico", "Page 6 Files/undo.ico"], desktop.save(@dir).map { |path| path.delete_prefix("#{@dir}/") }
        assert_match(/-File "%~dp0Page 6 Files\\releases\.ps1"\r\npause\r\n\z/, File.binread("#{@dir}/Fix Page 6 Releases.cmd"))
        assert_match(/releases\.ps1" undo\r\npause\r\n\z/, File.binread("#{@dir}/Undo Page 6 Fix.cmd"))
        assert desktop.files.reject { |name, _| name.end_with?(".ico") }.values.all?(&:ascii_only?)
    end

    def test_shortcuts_name_what_was_saved
        lines = desktop.shortcuts.lines(chomp: true).grep(/\ASet-Shortcut/)
        assert_equal ["Set-Shortcut 'Fix Page 6 Releases' 'Page 6 Files\\fix.ico' 'F'", "Set-Shortcut 'Undo Page 6 Fix' 'Page 6 Files\\undo.ico' 'U'"], lines
        lines.each do |line|
            name, icon = line.scan(/'(.*?)'/).flatten
            assert_includes desktop.files, "#{name}.cmd"
            assert_includes desktop.files, icon.tr("\\", "/")
        end
    end

    def test_icons_hold_every_size
        fix, undo = desktop.files.values_at("Page 6 Files/fix.ico", "Page 6 Files/undo.ico")
        refute_equal fix, undo
        count = fix.unpack("v3").last
        entries = Array.new(count) { |i| fix[6 + 16 * i, 16].unpack("C4v2V2") }
        assert_equal [16, 24, 32, 48, 64, 128, 0], entries.map(&:first)
        assert_equal fix.bytesize, entries.sum { |entry| entry[6] } + 6 + 16 * count
        entries.each { |entry| assert_equal [40, entry[0].nonzero? || 256], fix[entry[7], 8].unpack("V2") }
    end
end
