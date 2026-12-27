class Onyx::Macro
    TIME = /Default|\d+(?:\.\d)?/
    KINDS = {
        trigger: /TRIGGER IntList (?<id>-?\d+)(?:Q(?<cue>\d+(?:\.\d+)?))?/,
        release: /RELEASE IntList (?<id>-?\d+)/,
        pause: /PAU[SZ]E IntList (?<id>-?\d+)/,
        select: /SELECT IntList (?<id>-?\d+)/,
        select_main: /SELECTMAIN IntList (?<id>-?\d+)/,
        fader: /SET CL VALUE IntList (?<id>-?\d+) FaderValue (?<percent>\d+)%/,
        release_self: /REL THIS CUELIST/,
        release_range: /REL CUELISTS (?<from>\d+) TO (?<to>\d+)(?: Time (?<time>#{TIME})(?<dimmers_first> DIMFIRST)?)?/,
        release_bank: /REL BANKS (?<bank>\d+|INACTIVE)(?: Time (?<time>#{TIME})(?<dimmers_first> DIMFIRST)?)?/,
        release_all: /REL ALL(?: (?<scope>CL|OR))?(?: (?<mode>NormalRelease|ReleaseDimmersFirst))?(?: EXCEPT IL (?<id>\d+))?/,
        bank: /GOTO BANK (?<bank>\d+)(?: Main Console| Wing ID (?<wing>\d+))?/,
        sub_bank: /GOTO SUBBANK (?<bank>\d+)(?: Main Console| Wing ID (?<wing>\d+))?/,
        script: /SCRIPTEXECUTE (?<number>\d+)/,
        external: /EXTERNAL MACRO (?<number>\d+)/,
        timecode: /TIMECODE (?<action>Start|Pause|Reset)/,
        midi: /MIDI .+/
    }
    NONE = -2

    attr_reader :kind, :args

    def self.parse(line)
        new(line.strip)
    end

    def self.parse_all(data)
        lines(data).map { |line| new(line) }
    end

    def self.lines(data)
        data.to_s.split("\n").map(&:strip).reject(&:empty?)
    end

    def self.build(line)
        parse(line).tap { |macro| raise ArgumentError, "Onyx doesn't take the macro: #{line}" if macro.unknown? }
    end

    def self.trigger(id, cue: nil)
        build("TRIGGER IntList #{id}#{"Q#{cue}" unless cue.nil?}")
    end

    def self.release(id)
        build("RELEASE IntList #{id}")
    end

    def self.pause(id)
        build("PAUSE IntList #{id}")
    end

    def self.select(id)
        build("SELECT IntList #{id}")
    end

    def self.select_main(id)
        build("SELECTMAIN IntList #{id}")
    end

    def self.fader(id, percent)
        build("SET CL VALUE IntList #{id} FaderValue #{percent}%")
    end

    def self.release_self
        build("REL THIS CUELIST")
    end

    def self.release_range(from, to, time: "Default", dimmers_first: false)
        build("REL CUELISTS #{from} TO #{to} Time #{time}#{" DIMFIRST" if dimmers_first}")
    end

    def self.reset_timecode
        build("TIMECODE Reset")
    end

    def initialize(line)
        @line = line
        @kind, match = KINDS.lazy.map { |kind, pattern| [kind, /\A#{pattern}\z/.match(line)] }.find(&:last)
        @kind ||= :unknown
        @args = match.nil? ? {} : match.named_captures(symbolize_names: true).compact
    end

    def unknown?
        kind == :unknown
    end

    # The internal CueListId, never the number on the console
    def cue_list_id
        args[:id]&.to_i
    end

    def describe
        return to_s if cue_list_id.nil? || cue_list_id == NONE
        to_s.sub(/(?<= )#{cue_list_id}(?=Q| |\z)/) { |id| "#{id}<#{yield cue_list_id}>" }
    end

    def to_s
        @line
    end

    def ==(other)
        other.is_a?(Onyx::Macro) && to_s == other.to_s
    end
end
