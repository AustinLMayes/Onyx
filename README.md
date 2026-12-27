# Onyx Utils

Ruby API wrapper around the Obsidian Onyx lighting software SQL database.

It also builds what a running copy of Onyx needs to hear and reads what comes back. Tested against 4.32.

```ruby
onyx = Onyx::Live.new(runner)
onyx.cuelists.each { |cuelist| puts cuelist }

show = onyx.show
page = Onyx::Live::Edit.new(show, 9, show.rows(9).merge(1 => show.find("House")), {})
onyx.write(page, dir: "snapshots")
```

- **Getting to the lighting PC is up to you.** `runner` has one method, `run(powershell)`, which returns what the script printed. Given a block it yields each line as it comes.
- `Onyx::Live::Manager.new(io)` asks Onyx Manager on an open connection to its Telnet port. It only sends commands that read.
- `write` saves a snapshot first, checks each step took, and raises `Onyx::Live::Mismatch` if one didn't. `Onyx::Live::Edit.restore(show, snapshot)` puts it back.
- `Onyx::Macro` reads and builds cue macro lines.
