require_relative "test_helper"

class ManagerTest < Minitest::Test
    GREETING = "200-*************Welcome to Onyx Manager v4.0.1010 build 0!*************\r\n200-Type HELP for a list of available commands\r\n200 \r\n"

    class Port
        attr_reader :sent

        def initialize(reply)
            @reply = StringIO.new(GREETING + reply)
            @sent = +""
        end

        def gets = @reply.gets
        def write(text) = @sent << text
        def flush = nil
    end

    def test_active_cuelists
        port = Port.new("200 Ok\r\n00012 - DyLOS STOMP\r\n00009 - No Bottom PARs\r\n.\r\n")
        assert_equal({ 12 => "DyLOS STOMP", 9 => "No Bottom PARs" }, Onyx::Live::Manager.new(port).active)
        assert_equal "QLActive\r\n", port.sent
    end

    def test_never_sends_a_command_that_fires
        port = Port.new("")
        ["GQL 9", "RQL 9", "QLActive\r\nGQL 9", "raql"].each { |command| assert_raises(Onyx::Live::Error) { Onyx::Live::Manager.new(port).query(command) } }
        assert_empty port.sent
    end

    def test_a_closed_connection
        assert_raises(Onyx::Live::Error) { Onyx::Live::Manager.new(StringIO.new("")) }
        assert_raises(Onyx::Live::Error) { Onyx::Live::Manager.new(Port.new("200 Ok\r\n")).query("IsMxRun") }
    end
end
