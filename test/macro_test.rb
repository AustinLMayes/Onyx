require_relative "test_helper"

class MacroTest < Minitest::Test
    def test_reads_every_line_in_the_grammar
        {
            "TRIGGER IntList 53" => [:trigger, { id: "53" }],
            "TRIGGER IntList 53Q3.5" => [:trigger, { id: "53", cue: "3.5" }],
            "RELEASE IntList 70" => [:release, { id: "70" }],
            "PAUZE IntList 70" => [:pause, { id: "70" }],
            "SELECT IntList -2" => [:select, { id: "-2" }],
            "SELECTMAIN IntList 68" => [:select_main, { id: "68" }],
            "GOTO BANK 3 Main Console" => [:bank, { bank: "3" }],
            "GOTO BANK 3 Wing ID 0" => [:bank, { bank: "3", wing: "0" }],
            "GOTO SUBBANK 2" => [:sub_bank, { bank: "2" }],
            "SCRIPTEXECUTE 4" => [:script, { number: "4" }],
            "REL ALL" => [:release_all, {}],
            "REL ALL CL NormalRelease EXCEPT IL 9" => [:release_all, { scope: "CL", mode: "NormalRelease", id: "9" }],
            "SET CL VALUE IntList 12 FaderValue 75%" => [:fader, { id: "12", percent: "75" }],
            "REL CUELISTS 41 TO 50 Time Default" => [:release_range, { from: "41", to: "50", time: "Default" }],
            "REL CUELISTS 41 TO 50 Time 3.5 DIMFIRST" => [:release_range, { from: "41", to: "50", time: "3.5", dimmers_first: " DIMFIRST" }],
            "REL BANKS INACTIVE Time 2" => [:release_bank, { bank: "INACTIVE", time: "2" }],
            "REL THIS CUELIST" => [:release_self, {}],
            "EXTERNAL MACRO 1" => [:external, { number: "1" }],
            "TIMECODE Reset" => [:timecode, { action: "Reset" }],
            "MIDI DISABLE MIDI" => [:midi, {}]
        }.each do |line, (kind, args)|
            macro = Onyx::Macro.parse(line)
            assert_equal [kind, args, line], [macro.kind, macro.args, macro.to_s]
        end
    end

    def test_keeps_a_line_onyx_would_skip
        ["trigger IntList 5", "REL CUELISTS 1 TO 2 Time 2.25", "SET CL VALUE IntList 5 FaderValue 75"].each do |line|
            macro = Onyx::Macro.parse(line)
            assert_predicate macro, :unknown?
            assert_equal line, macro.to_s
        end
    end

    def test_builds_only_what_onyx_takes
        assert_equal "TRIGGER IntList 5Q2", Onyx::Macro.trigger(5, cue: 2).to_s
        assert_equal "REL CUELISTS 1 TO 9 Time 2.5 DIMFIRST", Onyx::Macro.release_range(1, 9, time: 2.5, dimmers_first: true).to_s
        assert_raises(ArgumentError) { Onyx::Macro.release_range(1, 9, time: 2.25) }
        assert_raises(ArgumentError) { Onyx::Macro.trigger("House") }
    end

    def test_describe_names_the_cuelist
        name = ->(id) { "list #{id}" }
        assert_equal "TRIGGER IntList 5<list 5>Q5", Onyx::Macro.trigger(5, cue: 5).describe(&name)
        assert_equal "SELECT IntList -2", Onyx::Macro.select(Onyx::Macro::NONE).describe(&name)
        assert_equal "REL ALL EXCEPT IL 9<list 9>", Onyx::Macro.parse("REL ALL EXCEPT IL 9").describe(&name)
    end
end
