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
- `Onyx::Live::Desktop.new(page:, cue:, last:).save(dir)` writes a release fix that runs on the lighting PC by itself: two launchers to double-click, fix and undo, and the script they run. `cue` is the cue that holds the releases and `last` is the position on the page to leave alone. Once those are on its desktop, run what `shortcuts` returns there, in the session of whoever is logged in, to make shortcuts to them with an icon and a hotkey, on the desktop and in the Start menu.
- `Onyx::Macro` reads and builds cue macro lines.
