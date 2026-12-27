require_relative "test_helper"

class LiveTest < Minitest::Test
    include Fixtures

    SEGMENT_CONFIG = 200

    class FakePC
        attr_reader :sent

        def initialize(data, ignore: nil)
            @data = Marshal.load(Marshal.dump(data))
            @ignore = ignore
            @sent = []
        end

        def run(script)
            return JSON.generate(@data) if script == Onyx::Live::Script.read_show
            lines = script.lines.map(&:chomp).grep(/\A(Remove-Button|Add-Button|Set-Macro) \d/)
            @sent << lines
            lines.each { |line| edit(line) unless @ignore&.match?(line) }
            ""
        end

        private

        def edit(line)
            case line
            when /\ARemove-Button (\d+) (\d+)\z/ then @data["MatrixV2"].reject! { |row| row.values_at("MatrixPage", "MatrixPosX") == [$1.to_i, $2.to_i] }
            when /\AAdd-Button (\d+) (\d+) (\S+)\z/ then add($1.to_i, $2.to_i, $3)
            when /\ASet-Macro (\d+) (\d+) (.+)\z/ then @data["CueValuesV3"].find { |row| row.values_at("CueListId", "Row") == [$1.to_i, $2.to_i] }["MacroData"] = $3.delete("'").split(",").join("\n")
            else raise "Unexpected line: #{line}"
            end
        end

        def add(page, x, number)
            id = @data["CueListsV3"].find { |row| row["VisCueListId"] == (number.to_f * 10000).round }["CueListId"]
            @data["MatrixV2"] << { "MatrixPage" => page, "MatrixPosX" => x, "MatrixPosY" => -1, "MatrixCueListId" => id }
        end
    end

    def data
        @data ||= JSON.parse(fixture("show-page6.json"))
    end

    def show
        @show ||= Onyx::Live::Show.new(data)
    end

    def prelim
        show.find("COLOR - Prelim Brand")
    end

    def change
        rows = show.rows(6).except(3).merge(11 => show.find("Yellow/Blue"))
        Onyx::Live::Edit.new(show, 6, rows, { [prelim, SEGMENT_CONFIG] => ["TRIGGER IntList 53", "RELEASE IntList 68"] })
    end

    def write(pc, edit)
        onyx = Onyx::Live.new(pc)
        Dir.mktmpdir do |dir|
            saved = nil
            onyx.stub(:sleep, nil) { onyx.write(edit, dir: dir) { |path| saved = [JSON.parse(File.read(path)), File.read(Onyx::Live.undo_script(path)), pc.sent.dup] } }
        ensure
            @saved = saved
        end
    end

    def test_reads_the_page
        assert_equal "GPC V3", show.title
        assert_equal ["122 COLOR - PreX Brand", "101 POWER DOWN"], show.rows(6).values_at(1, 20).map { |id| show.label(id) }
        assert_empty show.rows(9)
        assert_equal ["1", "0.01", "0.02"], show.cues(prelim).first(3).map { |cue| Onyx::Live::Show.number(cue.cue_id) }
        assert_equal "134 (deleted)", show.name(134)
    end

    def test_reads_live_cuelists
        cuelists = Onyx::Live::Cuelist.parse(fixture("cuelists.json"))
        assert_equal [12, "DyLOS STOMP", "1 Cue 1", 255], cuelists.first.then { |c| [c.number, c.name, c.current, c.level] }
        assert cuelists.all?(&:active?)
    end

    def test_watch_drops_the_heartbeat
        runner = Object.new
        def runner.run(_script)
            ["", "13:00:13.5 OFF  12 DyLOS STOMP", ""].each { |line| yield line }
        end
        seen = []
        Onyx::Live.new(runner).watch { |line| seen << line }
        assert_equal ["13:00:13.5 OFF  12 DyLOS STOMP"], seen
    end

    def test_write_saves_a_snapshot_before_sending_anything
        pc = FakePC.new(data)
        write(pc, change)
        snapshot, undo, sent = @saved
        assert_empty sent
        assert_equal [6, "GPC V3"], snapshot.values_at("page", "show")
        assert_match(/^Add-Button 6 3 227$/, undo)
        assert_equal [["Remove-Button 6 3"], ["Add-Button 6 11 227"], ["Set-Macro 41 3 'TRIGGER IntList 53','RELEASE IntList 68'"]], pc.sent
    end

    def test_restore_undoes_a_write
        pc = FakePC.new(data)
        write(pc, change)
        live = Onyx::Live.new(pc).show
        write(pc, Onyx::Live::Edit.restore(live, @saved.first))
        after = Onyx::Live.new(pc).show
        assert_equal [show.rows(6), show.macros(prelim, SEGMENT_CONFIG)], [after.rows(6), after.macros(prelim, SEGMENT_CONFIG)]
    end

    def test_the_undo_script_restores_without_the_gem
        pc = FakePC.new(data)
        write(pc, change)
        pc.run(@saved[1])
        after = Onyx::Live.new(pc).show
        assert_equal [show.rows(6), show.macros(prelim, SEGMENT_CONFIG)], [after.rows(6), after.macros(prelim, SEGMENT_CONFIG)]
    end

    def test_write_stops_at_the_stage_that_did_not_take
        { /\ARemove/ => 1, /\AAdd/ => 2, /\ASet/ => 3 }.each do |ignore, stages|
            pc = FakePC.new(data, ignore: ignore)
            assert_raises(Onyx::Live::Mismatch) { write(pc, change) }
            assert_equal stages, pc.sent.size
        end
    end

    def test_refuses_what_could_break_out_of_the_script
        ["TRIGGER IntList 5'; Stop-Process", "a\"b", "x<y/>"].each do |line|
            assert_raises(RuntimeError) { Onyx::Live::Edit.new(show, 6, show.rows(6), { [prelim, SEGMENT_CONFIG] => [line] }) }
        end
    end

    def test_refuses_another_shows_snapshot
        assert_raises(RuntimeError) { Onyx::Live::Edit.restore(show, data.merge("show" => "Easter")) }
    end
end
