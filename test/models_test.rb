require_relative "test_helper"

class ModelsTest < Minitest::Test
    class Client
        attr_reader :queries

        def initialize(rows)
            @rows = rows
            @queries = []
        end

        def execute(query)
            @queries << query
            @rows
        end
    end

    def test_finds_by_column_from_a_showfile_row
        client = Client.new([{ "CueListID" => 47, "VisCueListID" => 1050000, "CueListName" => "SEG - PreX" }])
        cuelist = nil
        capture_io { cuelist = Onyx::Cuelist.from_name(client, "SEG - PreX") }
        assert_equal ["SELECT * FROM CueListsV3 WHERE cueListName = 'SEG - PreX'"], client.queries
        assert_equal [47, 1050000, "SEG - PreX", 50], [cuelist.cue_list_id, cuelist.vis_cue_list_id, cuelist.cue_list_name, cuelist.priority_level]
    end

    def test_a_cue_with_no_macros
        assert_empty Onyx::Cue.new.macros
    end

    def test_edits_a_cues_macros
        cue = Onyx::Cue.new
        cue.add_macro(Onyx::Macro.trigger(5))
        cue.add_macro("REL THIS CUELIST")
        assert_equal "TRIGGER IntList 5\nREL THIS CUELIST", cue.macro_data
        assert_equal %i[trigger release_self], cue.parsed_macros.map(&:kind)
        cue.remove_macro(Onyx::Macro.trigger(5))
        assert_equal ["REL THIS CUELIST"], cue.macros
    end
end
