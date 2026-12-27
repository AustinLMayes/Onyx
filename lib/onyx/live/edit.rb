class Onyx::Live::Edit
    COLUMNS = 20

    attr_reader :page, :rows, :macros

    def self.restore(show, snapshot)
        saved = show.saved(snapshot)
        page = snapshot["page"] || saved.pages.first
        cues = snapshot["CueValuesV3"].map { |cue| [cue["CueListId"], cue["CueId"]] }.reject { |key| saved.macros(*key) == (show.cue?(*key) ? show.macros(*key) : []) }
        new(show, page, saved.rows(page), cues.to_h { |key| [key, saved.macros(*key)] })
    end

    # macros is { [cuelist id, cue id] => lines }. A release of a deleted cuelist doesn't count as a difference unless exact
    def initialize(show, page, rows, macros, exact: false)
        @show = show
        @page = page
        @rows = rows
        @macros = macros
        @exact = exact
        ids.each { |id| show.number(id) }
        raise "Pages and positions are numbers" unless [page, *rows.keys].all?(Integer)
        check_lines(macros.values)
    end

    def ids
        (rows.values + macros.keys.map(&:first)).uniq
    end

    def empty?
        stages.empty?
    end

    def removes
        @show.rows(page).reject { |x, id| rows[x] == id }
    end

    def adds
        rows.reject { |x, id| @show.rows(page)[x] == id }.sort.to_h
    end

    def changed_macros
        macros.reject { |key, lines| matches?(@show, key, lines) }
    end

    def stages
        kept = @show.rows(page).except(*removes.keys)
        [
            [removes.keys.map { |x| remove_line(x) }, ->(live) { check_rows(live, kept) }],
            [adds.map { |x, id| add_line(x, id) }, ->(live) { check_rows(live, rows) }],
            [changed_macros.map { |key, lines| macro_line(key, lines) }, method(:verify)]
        ].reject { |lines, _| lines.empty? }
    end

    def verify(live)
        check_rows(live, rows)
        key, lines = macros.find { |key, lines| !matches?(live, key, lines) }
        raise Onyx::Live::Mismatch, "#{live.name(key.first)} has #{live.macros(*key).join(", ")}, expected #{lines.join(", ")}" unless key.nil?
    end

    def snapshot
        @show.snapshot(ids, page)
    end

    def undo_lines
        before = @show.rows(page)
        check_lines(macros.keys.map { |key| @show.macros(*key) })
        last = [COLUMNS, *before.keys, *rows.keys].max
        (1..last).map { |x| remove_line(x) } + before.sort.map { |x, id| add_line(x, id) } + macros.keys.map { |key| macro_line(key, @show.macros(*key)) }
    end

    private

    def check_lines(lines)
        bad = lines.flatten.grep_v(/\A[\w %.-]+\z/)
        raise "Unexpected macro: #{bad.first}" if bad.any?
    end

    def matches?(live, key, lines)
        return live.macros(*key).sort == lines.sort if @exact
        [live.macros(*key), lines].map { |l| l.reject { |line| dead_release?(live, line) }.sort }.uniq.size == 1
    end

    def dead_release?(live, line)
        macro = Onyx::Macro.parse(line)
        macro.kind == :release && !live.exists?(macro.cue_list_id)
    end

    def check_rows(live, wanted)
        has = live.rows(page)
        x = (has.keys | wanted.keys).sort.find { |pos| has[pos] != wanted[pos] }
        return if x.nil?
        names = [has[x], wanted[x]].map { |id| id.nil? ? "nothing" : live.name(id) }
        raise Onyx::Live::Mismatch, "x#{x} has #{names.first}, expected #{names.last}"
    end

    def remove_line(x)
        "Remove-Button #{page} #{x}"
    end

    def add_line(x, id)
        "Add-Button #{page} #{x} #{@show.number(id)}"
    end

    def macro_line(key, lines)
        "Set-Macro #{key.first} #{@show.cue(*key).row} #{lines.empty? ? "''" : lines.map { |line| "'#{line}'" }.join(",")}"
    end
end
