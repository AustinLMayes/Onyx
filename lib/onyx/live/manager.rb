class Onyx::Live::Manager
    # Manager fires cues on this same port, so anything not listed here is refused
    READS = %w[QLActive QLList IsMxRun IsSchRun Help]

    def initialize(io)
        @io = io
        read_until { |line| line == "200" }
    end

    def query(command)
        raise Onyx::Live::Error, "Only #{READS.join(", ")} can be sent to Manager, not #{command}" unless READS.include?(command)
        @io.write("#{command}\r\n")
        @io.flush
        read_until { |line| line == "." }.drop(1)
    end

    def active
        cuelists("QLActive")
    end

    def all
        cuelists("QLList")
    end

    private

    def cuelists(command)
        query(command).filter_map { |line| line.match(/\A(\d+) - (.*)\z/)&.captures }.to_h { |number, name| [number.to_i, name] }
    end

    def read_until
        lines = []
        loop do
            line = @io.gets
            raise Onyx::Live::Error, "Manager hung up" if line.nil?
            line = line.strip
            return lines if yield line
            lines << line
        end
    end
end
