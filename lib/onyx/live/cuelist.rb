Onyx::Live::Cuelist = Data.define(:id, :number, :name, :active, :cues, :current, :next, :level) do
    def self.parse(json)
        JSON.parse(json).map { |row| new(**row.transform_keys(&:to_sym)) }
    end

    def active?
        active
    end

    def to_s
        "#{number} #{name} (id #{id}) | cue '#{current}' next '#{self.next}' level #{level}#{" inactive" unless active?}"
    end
end
