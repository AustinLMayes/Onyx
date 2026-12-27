class Onyx::Live::Show
    attr_reader :data

    def self.number(vis_cue_list_id)
        format("%g", vis_cue_list_id / 10000.0)
    end

    def self.parse(json)
        new(JSON.parse(json))
    end

    def initialize(data)
        @data = data
        @pages = data["MatrixV2"].map { |row| Onyx::Matrix.from_row(row) }.group_by(&:matrix_page)
        @cuelists = data["CueListsV3"].map { |row| Onyx::Cuelist.from_row(row) }.to_h { |c| [c.cue_list_id, c] }
        @cues = data["CueValuesV3"].map { |row| Onyx::Cue.from_row(row) }.to_h { |c| [[c.cue_list_id, c.cue_id], c] }
    end

    def title
        data["show"]
    end

    def pages
        @pages.keys.sort
    end

    def rows(page)
        @pages.fetch(page, []).to_h { |button| [button.matrix_pos_x, button.matrix_cue_list_id] }
    end

    def cuelists
        @cuelists.values.sort_by(&:vis_cue_list_id)
    end

    def find(ident)
        found = @cuelists.keys.select { |id| name(id) == ident || number(id) == ident }
        raise "Cuelist not found: #{ident}" if found.empty?
        raise "#{ident} is more than one cuelist, use a number: #{found.map { |id| number(id) }.join(", ")}" if found.size > 1
        found.first
    end

    def exists?(id)
        @cuelists.key?(id)
    end

    def name(id)
        exists?(id) ? @cuelists[id].cue_list_name : "#{id} (deleted)"
    end

    def number(id)
        raise "Cuelist #{id} isn't in the show" unless exists?(id)
        self.class.number(@cuelists[id].vis_cue_list_id)
    end

    def label(id)
        exists?(id) ? "#{number(id)} #{name(id)}" : name(id)
    end

    def cues(id)
        @cues.values.select { |cue| cue.cue_list_id == id }.sort_by(&:row)
    end

    def cue?(id, cue_id)
        @cues.key?([id, cue_id])
    end

    def cue(id, cue_id)
        @cues[[id, cue_id]] || raise("#{name(id)} has no cue #{self.class.number(cue_id)}")
    end

    def macros(id, cue_id)
        cue(id, cue_id).macros
    end

    def snapshot(ids, page)
        ids = (ids + rows(page).values).uniq
        tables = %w[CueListsV3 CueValuesV3].to_h { |table| [table, data[table].select { |row| ids.include?(row["CueListId"]) }] }
        data.merge("page" => page, "MatrixV2" => data["MatrixV2"].select { |row| row["MatrixPage"] == page }, **tables)
    end

    def saved(snapshot)
        raise "The snapshot is of #{snapshot["show"]}, the live show is #{title}" unless snapshot["show"] == title
        self.class.new(snapshot)
    end
end
