# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.2.1] - Unreleased

### Fixed

- Presets that include a long or large custom sound now import instead of failing with "Invalid .blankie file". Thanks to **msaario** for the report.

## [2.2.0] - 2026-12-15

Blankie 2.2 adds Musical Kaleidoscopes, sounds made of more than 100 layers that each brighten and fade on their own, with a visual kaleidoscope you can touch. There's also a Library with tabs and search on iPhone, an equalizer for every sound and a new What's New page in Settings.

**New license:** Starting with 2.2, Blankie's source code is licensed under the GPL (version 3 or later). Some earlier versions of Blankie were released under the MIT License. See the license bundled with the app for details.

### Added

- **Musical Kaleidoscopes** - A kaleidoscope makes endless patterns using mirrors, lenses and colorful glass. Blankie now does something similar with sound. Using more than 100 layers of sound, each one brightening and fading on its own, Blankie's Kaleidoscope keeps the sound shifting into something new. What you hear is created live, no loops, and is best experienced with headphones.
  - **A visual kaleidoscope to play with too (iPhone, iPad and Mac)** - Listen to a Kaleidoscope on its own and experience an interactive kaleidoscope that moves in time with the sound. Drag to move it yourself. On iPhone, tap it to focus and hide the controls, and on Mac go full screen.
  - **Still when you want it to be** - With Reduce Motion on, the visual holds still until you move it yourself.
- **Search the Library (iPhone)** - A new **Search** tab finds any preset, Kaleidoscope or sound by name.
- **Start a mix from any sound** - Playing one sound on its own? Tap **+** to add another and hear them together. Save it as a preset, or let it go.
- **An equalizer for each sound** - When a sound is almost right, open its editor and tap **Equalizer**. Pick a preset like **Reduce Bass** or **Old Radio**, or drag the seven bands yourself while the sound plays. It works on built-in sounds, your own imports and Kaleidoscopes, and it travels with the presets you share. Thanks to **Delphi** for the suggestion.
- **What's New** - Each update's highlights now live in **Settings → What's New**, and a card at the top of the Library points you there after an update. On the Mac, it's also in **Blankie → What's New**. You can open the page from a `blankie://whatsnew` link too. **Full Changelog** at the bottom opens every change in the release you're viewing on blankie.rest.
- **On-device translation** - What's New and the software license (**About → Software License**) are written in English. If Blankie is set to a language other than English, Apple's translation on your device can show them in your language (where available).
- **Widgets on Mac** - Blankie's Now Playing, Favorites, Quick Mix and Pinned Sound widgets now work on the Mac too. Add them to your desktop, then click a preset or sound to play it without opening Blankie. Thanks to **ke0pci** and **rosenkrieger** for the suggestion.
- **A small Favorites widget** - The Favorites widget now comes in a small size that holds up to four of your favorites.
- **Favorite from the Lock Screen (iOS 27)** - Now Playing on the Lock Screen has a **Favorite** button for the preset or sound that's playing.
- **Ask Siri for a sound (iOS 27)** - Siri can find and play Blankie's sounds, Kaleidoscopes and presets when you ask for them by name, and can add what's playing to your favorites.

### Changed

- **The Library has tabs on iPhone** - **Home** keeps your favorites, presets and Quick Mix. **Kaleidoscopes** and **Sounds** each get a tab of their own, and the playback controls sit just above the tab bar. On iPad and Mac, Kaleidoscopes open from their own row in the sidebar.
- **Frosted title and control bars (Mac)** - The top and bottom of the Mac window now blur whatever artwork is behind them.
- **Brown Noise in every language** - Brown Noise now goes by its own name in every language Blankie supports, not just English, with a new subtitle: "Deep, smooth rumble."
- **Apple's wording in every language** - Labels across Blankie now use the words Apple uses in each language, like "minuteur" for the French sleep timer, and Quick Mix and Spatial Mix have their own names in every language. In English, Blankie Volume with Media is now simply **Volume with Media** which can more easily follow Apple's official translations. Siri also understands a few more phrases in each language.
- **First-run setup in every language** - The welcome screens now appear in every language Blankie supports, with less to read on each one.
- **Better experience on Apple HomeView** - Quick Mix now works on HomeView, and its tiles light up while their sounds play. **Home** shows your favorites as big artwork tiles. Home now also has buttons to set a **Sleep Timer** and change the volume of each sound in the playing preset.
- **Letter headings in CarPlay** - **Presets** and **Sounds** in CarPlay now have a heading for each letter, so a long list is quicker to scan.
- **Lighter Kaleidoscopes** - Kaleidoscopes now take about a third of the processing they did before.

### Fixed

- Blankie no longer crashes on iPhone and iPad when Low Power Mode turns on or audio moves to headphones or another speaker. A rare crash when audio switches devices is also fixed on Mac.
- At the largest accessibility text sizes, first-run setup now scrolls, so the sound list shows up, every step can be finished and no text is cut off.
- The loudest moments of boosted sounds like Fireplace no longer go past full scale on their way to your speakers, which could crackle on some devices. Quieter mixes play exactly as before.
- Tapping Pause on a widget after Blankie was force-quit no longer starts playback.
- Choosing a sound or preset in Spotlight plays it, instead of only opening Blankie.
- First-run setup and the sound credits in About now sort sounds by the names you see.
- Importing a custom sound that runs for hours no longer crashes Blankie on iPhone and iPad, and long imports finish much faster, with a progress bar and a Cancel button. Large MP3 and AAC files now keep their original audio instead of being converted again. Thanks to **Brandon** for the report.
- Previewing a sound in its editor while it's playing on its own page plays it again, instead of showing Stop with nothing to hear. The sound also stays highlighted in the sidebar while the preview plays.
- On HomeView, Blankie would stop playing when you left the HomeView app, and lists and artwork were incorrectly sized for its screen.
- In Italian, Cancel buttons say "Annulla" instead of "Elimina", which means Delete.
- On iOS 27, a running sleep timer shows on the Lock Screen and in CarPlay's Now Playing again (for example, "20 Minute Timer"), and tapping it in CarPlay opens the timer.

## [2.1.0] - 2026-10-28

Blankie 2.1 adds Home Screen widgets on iPhone and iPad, Siri and Shortcuts actions, Spotlight search, a wider iPad layout and support for iPhone Duo.

### Added

- **Home Screen widgets (iPhone and iPad)** - Four widgets for your Home Screen: Now Playing shows what's on with playback controls, Favorites and Quick Mix start a mix in a tap, and Pinned Sound keeps a single preset or sound ready to go. Favorites and Quick Mix let you pick a custom widget color, and on iOS 27 they add a portrait XL size (including per-sound volume buttons in XL Quick Mix). Thanks to **ke0pci** and **rosenkrieger** for the suggestion.
- **Siri, Shortcuts and Spotlight** - Ask Siri on iPhone and iPad to start a preset, play a sound or set a sleep timer. On Mac, iPhone and iPad, Blankie's Shortcuts actions let you automate playback, presets, sounds, sleep timers and volume. Presets and sounds also show up in Spotlight search. Siri phrases are translated into all supported languages.
- **Sound descriptions and subtitles** - Built-in sounds now have a short subtitle and description. The subtitle appears when you play a sound on its own, pick sounds for a preset or browse Manage Sounds. Thanks to **TheFrenchGhosty** for the suggestion.
- **iPhone Duo support** - Layouts for every iPhone Duo posture. When unfolded, Now Playing and the Sound Mixer split across the two pages with the crease between them. Set the phone down half-folded on a nightstand and the upright screen shows your artwork and title while the flat half holds two rows of sound tiles and the playback bar. Folding or closing the phone never interrupts playback or open editors.
- **Wider layout on iPad** - Preset headers with artwork, dedicated Quick Mix controls, a Now Playing view that can keep your sound tiles or sleep timer open beside it and side-docked preset and sound editors.
- **Preset artwork behind the mixer (Mac)** - A preset's background artwork now appears dimmed behind the sound grid on Mac, matching iPhone and iPad.

### Changed

- **Now Playing opens first on iPhone** - Selecting a preset or sound on iPhone now opens Now Playing first, with buttons for the Sound Mixer, AirPlay and the sleep timer right below the volume slider. Previous and Next step between favorites without switching screens. Quick Mix still opens straight to its tiles. If you prefer presets to open directly to the sound grid, turn off **Open to Now Playing** in **Settings → Display**.
- **Continuous playback in Now Playing (OS 27)** - On iOS 27, iPadOS 27 and macOS 27, Blankie uses Apple's updated Now Playing API to keep playback state in sync across the Lock Screen, Control Center, AirPods and CarPlay. Ambient mixes now report as continuous playback, which hides the looping progress bar unless a sleep timer is counting down. To bring the progress bar back, turn off **Show Playback as Continuous** in **Settings → Playback & Sounds**.
- **Custom sounds in Quick Mix** - Imported sounds can now be added to Quick Mix in the app, in CarPlay and in the Quick Mix widget.
- **Artwork selection UI** - The preset editor now separates background artwork (shown behind your sound tiles) and Lock Screen animated artwork into two preview tiles.
- **Quick Look preset preview artwork (iOS)** - Shared `.blankie` files without custom artwork now display Blankie's default fallback artwork in Quick Look.
- **Sound subtitles in Now Playing** - When playing a single sound on its own, its subtitle ("Soft, steady rainfall") now appears under the title on the Lock Screen, in Control Center and in CarPlay.
- **Deep Noise is now called Brown Noise** - The built-in Deep Noise sound is called Brown Noise in English. Presets that use it keep working, and if you renamed it yourself, your name stays.
- Improved translations across all 12 languages and added Canadian English.

### Fixed

- Fixed an issue where Blankie could report as playing while silent, resume unexpectedly or briefly play a previous mix when starting a preset from CarPlay, Siri or a widget.
- Mix changes made right before switching presets, opening Quick Mix or playing a single sound are now saved before switching. Deleting your last custom preset no longer leaves Blankie without a selected preset, and if your last preset can't be restored at launch, Blankie opens to the Library instead of a stand-in preset.
- Fixed Lock Screen state bugs where Blankie could still show as playing after pausing, display stale artwork or leave the Previous and Next buttons disabled after launch.
- Presets with no sounds can be opened from the Library, and Now Playing now says when a preset has nothing to play and points you to the editor or Sound Mixer instead of silently disabling Play.
- Now Playing at the largest text sizes shows titles and subtitles in full and keeps every control on screen, and iPhone landscape lines the artwork up with its controls.
- Adding time to a sleep timer right as it expires no longer stops playback.
- Fixed crashes and data loss when importing presets or custom sounds, including custom sounds disappearing from presets, continuing to play after removal or crashing when longer than 25 hours. Corrupted audio files no longer crash the sound editor.
- Interrupted app data migrations now resume cleanly on the next launch.
- Renamed or deleted presets and sounds now update immediately in widgets, Siri and Spotlight.
- Credits shows built-in sound names in your language, and sound lists sort by the names you see.
- CarPlay now matches the car's light or dark appearance, shows built-in sound names in your language, enables Previous and Next immediately on launch, syncs favorites and preset edits with iPhone and pauses "Mix with Other Audio" while connected so dashboard controls stay dedicated to Blankie.
- On Mac, the main window uses a solid background again, Autoplay on Open only triggers at launch, re-enabling Show in Menu Bar restores the menu bar icon immediately, the menu bar shows built-in sound names in your language and the View menu no longer appears twice.

## [2.0.2] - 2026-06-28

### Added

- **Keyboard shortcuts for playback (macOS)** - Press Space to play or pause. Use ⌘← and ⌘→ to step through your favorites, and ⌘↑ and ⌘↓ to raise or lower the volume. They're listed in the Controls menu and under Help → Keyboard Shortcuts.
- **Translations in Quick Look preview for shared presets (iOS)** - The Quick Look previews added in Blankie 2.0.1 now have translations in 12 languages.
- **Improved translations in several languages** - Corrected accents, grammatical gender, capitalization and word choice so the text reads more naturally.

### Fixed

- **iPad lock screen animations** - On iPad, lock screen animations were missing the correct aspect ratio videos. Each one now loads the correct version for the iPad lock screen.
- **Multiple translation fixes** - Some areas were incorrectly defaulting to English even when translated text was available.

## [2.0.1] - 2026-06-24

A quick follow-up to 2.0 with two small additions and a handful of fixes.

### Added

- **Quick Look preview for shared presets (iOS)** - Tap a `.blankie` file in Messages or Files and you'll see the preset's name, artwork, and sound count, plus how to add it to Blankie.
- **Collapsible Library sections** - Collapse the Sounds and Presets lists in your Library. Blankie remembers what you left open.

### Changed

- **Import sounds of any length**: Removed unnecessary two-hour cap on custom sounds.

### Fixed

- White Noise had an audible seam where its loop repeated. It's been re-cut to loop cleanly.
- A preset made from your currently playing sounds might not have working lock screen and Control Center controls until you changed presets.
- On iPad, the Now Playing screen and some sheets opened as floating cards instead of filling the screen.
- Tapping a sound while everything was paused only selected it without starting playback
- The Apple Intelligence preset name suggestion wasn't showing its spinner while it was generating.
- Improved localizations for some languages.

## [2.0.0] - 2026-06-23

Blankie 2 brings Blankie to iPhone and iPad, adds CarPlay, and rebuilds the Mac app around a Library sidebar with Liquid Glass throughout.

### Breaking

- The minimum macOS version to use Blankie is now macOS 26 (Tahoe)

### Added

- **iPhone and iPad support** - Blankie is now a universal app, with layouts that adapt to each screen, iPad Split View, and an iPad sidebar for favorite presets, Quick Mix, and settings.
- **CarPlay support** - Connect Blankie for iPhone to your car with CarPlay for a tabbed infotainment interface. A Home tab shows what's playing plus your recents and favorites, a Presets and Soundss tabs lists everything A to Z and Quick Mix lets you make simple mixes. Blankie's Now Playing screen also gives you one-tap favoriting, a simple preset editor and a sleep timer you can set or cancel right from CarPlay.
- **Menu bar control (macOS)** - Added a new popover to browse your Library, mix sounds, and start a timer without opening the main window. There's also options in settings to run Blankie from the menu bar only or hide the Dock icon when the window is closed.
- **Custom sounds** - Blankie now lets you import your own audio files and play them alongside the built-in library, with automatic loudness matching so they play right at a comparable volume. Import most audio formats with the option to convert to AAC to save space . Thanks to **Brandon** for the report and suggestion.
- **Ten new built-in sounds** - Airplane, Ambient Synth, Deep Noise, Fan, Forest, Gentle Guitar, Green Noise, Laundry Room, Lo-Fi Beats and Warm Piano
- **Music Loops** - some loops are now tagged as music, which tells a preset to only play one music loop at a time. Start another music loop and it will replace the playing one. Ambient Synth, Gentle Guitar, and Lo-Fi Beats come tagged, and you can tag your own imports too.
- **Favorites** - star presets or individual sounds to promote them in the iPad sidebar and CarPlay and step through them with system-wide Now Playing next/previous controls
- **Single sound playback** - play and favorite any sound on its own without making a preset
- **Lock screen animations** (iPhone) - choose from multiple video backgrounds that play on your lock screen while Blankie plays
- **Spatial Audio, experimental** - opt in via Settings to place a preset's sounds around you on a draggable map, rendered binaurally on any headphones with optional head tracking on supported AirPods
- **Apple Intelligence name and icon suggestions** - Where enabled/available, Blankie will use the on-device Apple Intelligence model to suggest a display name and icon when importing a sound (based on the file name), or a preset name based on the attached sounds. There is also one-tap re-roll and undo for each. The feature is available when importing/creating or editing sounds and presets.
- **Quick Mix** (iPhone and iPad) - a lightweight soundboard for starting sounds quickly without saving a preset
- **Now Playing screen** (iPhone and iPad) - a full-screen view with animated artwork, previous/play/next controls, a volume slider, and an AirPlay route picker. Swipe down anywhere to dismiss.
- **Library** - browse favorites, presets, and single sounds with artwork thumbnails, plus an Import menu for new presets, audio files, and `.blankie` files. On macOS, a new sidebar replaces the preset dropdown and hamburger menu.
- **Sleep timer** - stop playback after a set time, with the option to add more time on the fly
- **Make a preset from playing sounds** - When you're on the built-in "All Blankie Sounds" preset, a simple button offers to start a new preset from your current mix
- **Smooth fades and crossfades** - sounds ease in and out when played, paused, or toggled, and switching presets crossfades between mixes
- Preset import and export as `.blankie` files for sharing
- Per-sound Fade In and Out, Preset Use Only, Loop and Randomize Start options
- Per-preset theme overrides (view mode, accent color, background blur)
- Drag to reorder sounds in both grid and list views
- Interactive onboarding on first launch. Onboarding is always skippable and finishes on your new preset.
- Settings to toggle sound name labels and a visual progress border around playing sounds
- **App icon picker** - choose your ideal app icon from a grid in Settings, with twelve accent-color variants, a Dark version and a few others
- A heads-up at launch when the app volume is turned all the way down
- **VoiceOver support** - labeled controls throughout, sliders that announce and adjust volume, sounds that announce their selection state, grouped sound credits and color pickers, and a Now Playing screen that properly holds focus
- **Full keyboard control of the sound grid** (macOS) - Tab to any sound, Space to toggle it, arrow keys to adjust its volume
- **Dynamic Type support** - text scales to the preferred reading size with adaptive layouts and 44-point minimum touch targets, with larger text styles on macOS
- Polish (Polski) translation support (thanks to **Kristopheros**) and additional machine translations for new strings of existing localizations

### Changed

- New app icon, redesigned for Liquid Glass with dark and tinted variants
- Rebuilt on new audio engine so loudness normalization runs live and can now genuinely boost quiet sounds to the library's target level, a peak limiter on the final mix can prevent clipping and playback can survive output-device switches and system audio resets
- Improved the built-in sound library: re-normalized every sound with two-way K-weighted (LUFS) loudness analysis so the whole library plays at a consistent level, migrated all built-in sounds to M4A (AAC), recut the loops on most sounds so they now repeat without audible seams. Most notably, replaced the fireplace sound entirely, and made train a longer loop from the same source (thanks to **fuzzy76** for flagging the old one).
- Blankie now always uses the dark system appearance on every platform to improve contrast and readability
- The Mac window now adapts its minimum size to the sidebar and opens at a roomier default size
- The Dock icon badge that shows when Blankie is paused (macOS) is now configurable
- Rebuilt Settings and Preferences rows with SwiftUI (Picker, LabeledContent, NavigationLink) so assistive technologies handle them natively
- Rebuilt the documentation website on Astro 6
- Improved German (Deutsch) translations - thanks to **H. Rapp**
- Improved Spanish (Español) translations - thanks to **Dizz7**

### Fixed

- If Blankie's global volume was saved at zero, it now prompts a warning on relaunch instead so you'll know what sounds aren't audible

### Removed

- macOS — "Hide Inactive Sounds" option: To hide sounds you do not wish to see, make a new preset.

## [1.0.13] - 2025-10-27

### Added

- Hungarian (Magyar) translation support - thanks to **Balázs**

## [1.0.12] - 2025-06-01

### Added

- Korean (한국어) translation support - thanks to **Jinhwan Kim**

### Fixed

- Fixed missing Japanese translation for a help label in the Preferences window

## [1.0.11] - 2025-05-30

### Added

- Japanese (日本語) translation support - thanks to **yoshida-uji**

### Changed

- Improved some German (Deutsch) translations

## [1.0.10] - 2025-05-29

### Added

- Portuguese (Português, pt-PT) translation support - thanks to **Júlio Coelho**

## [1.0.9] - 2025-05-27

### Changed

- Improved French (Français) translations - thanks to **Richard_M**
- Improved Chinese, Simplified (简体中文) translations - thanks to **kur1k0**
- Fixed an issue where the app wasn't restarting properly after language changes
- Improved translation credits layout

## [1.0.8] - 2025-05-21

### Added

- Italian (Italiano) translation support - thanks to **davnr**
- Language selection in Preferences (requires app restart)

### Changed

- Improved translation system with language picker

## [1.0.7] - 2025-05-15

### Added

- Turkish (Türkçe) translation support - thanks to **aybarsnazlica**
- Homebrew cask installation support (`brew install --cask blankie`)

## [1.0.6] - 2025-04-28

### Added

- Community translation templates available at blankie.rest/i18n
- Ability to submit translations without developer experience

### Changed

- Improved Spanish (Español) translations - thanks to **Chuskas**

## [1.0.5] - 2025-04-21

### Added

- Multi-language support for:
  - Spanish (Español)
  - German (Deutsch)
  - French (Français)
  - Chinese, Simplified (简体中文)

### Fixed

- UI adjustments for proper text display in all languages
- Minor UI issues

## [1.0.4] - 2025-04-04

### Added

- **Mac App Store availability** - Blankie is now available on the Mac App Store
- High-quality white noise and pink noise sound files (m4a format)
- Comprehensive FAQ document
- FAQ page on website
- Contributing page on website
- Enhanced Credits page with detailed attribution
- Proper app delegate for better lifecycle management

### Changed

- **Major project reorganization** - all source files now in centralized `/Blankie` directory
- Modernized build settings and project configuration
- Improved sound attribution with better metadata
- Enhanced sound credits display
- Updated website visuals and styling
- Better integration with macOS media controls and Now Playing
- Improved code organization with logical file structure

### Fixed

- Media control buttons not properly reflecting application state
- Preset management and display in Now Playing widget
- Sound initialization issues causing incorrect playback state on startup

## [1.0.3] - 2025-01-12

### Added

- Unified menus - combined vertical ellipsis and title bar menus
- Theme picker reintroduced - accent color customization from main window
- `WindowDefaults` and `WindowObserver` for better window management
- Debounced volume adjustments for performance
- `Link+pointHandCursor` extension for better visual feedback

### Changed

- **Breaking**: Minimum macOS requirement updated to macOS 14.5+ (Sonoma)
- Improved handling of window positions, inactive sound visibility, and global volume settings
- Enhanced "About Blankie" view consistency
- Refactored menu system for simpler navigation
- Moved `WindowObserver.swift` to `/UI/Windows`
- Enhanced error handling UI with modern SwiftUI conventions

### Fixed

- Volume changes not saving reliably or applying correctly
- Window position and size restoration across sessions

### Removed

- Unused resources and redundant code

## [1.0.2] - 2025-01-11

### Added

- blankie.rest website launch
- GitHub stars component on website
- Dynamic sound loading from JSON metadata
- Command menu toggle for showing/hiding inactive sounds
- Help menu link to blankie.rest/usage
- Detailed licensing information in About view
- Unit tests for AudioManager, PresetManager, and SoundManager
- Promo and social Open Graph images
- Docker script for website development

### Changed

- Migrated sounds metadata to `sound.json` for better structure
- Simplified new preset creation (no naming required first)
- "Now Playing" artwork, title, and info reflect current preset changes
- Enhanced toggle behavior for sound playback
- Website migrated from Jekyll to Astro (100 Lighthouse score)
- Updated README with sound credits
- Fixed keyboard shortcut for toggle (#4)

### Fixed

- Excess padding removed from icons
- Fixed relative image paths
- Optimized PNG alpha padding

## [1.0.1] - 2025-01-06

### Changed

- Refactored preset management system (#9)

## [1.0.0-alpha] - 2025-01-03

### Added

- Initial alpha release
- TestFlight availability

[Unreleased]: https://github.com/codybrom/blankie/compare/v2.2.1...HEAD
[2.2.1]: https://github.com/codybrom/blankie/compare/v2.2.0...v2.2.1
[2.2.0]: https://github.com/codybrom/blankie/compare/v2.1.0...v2.2.0
[2.1.0]: https://github.com/codybrom/blankie/compare/v2.0.2...v2.1.0
[2.0.2]: https://github.com/codybrom/blankie/compare/v2.0.1...v2.0.2
[2.0.1]: https://github.com/codybrom/blankie/compare/v2.0.0...v2.0.1
[2.0.0]: https://github.com/codybrom/blankie/compare/v1.0.13...v2.0.0
[1.0.13]: https://github.com/codybrom/blankie/compare/v1.0.12...v1.0.13
[1.0.12]: https://github.com/codybrom/blankie/compare/v1.0.11...v1.0.12
[1.0.11]: https://github.com/codybrom/blankie/compare/v1.0.10...v1.0.11
[1.0.10]: https://github.com/codybrom/blankie/compare/v1.0.9...v1.0.10
[1.0.9]: https://github.com/codybrom/blankie/compare/v1.0.8...v1.0.9
[1.0.8]: https://github.com/codybrom/blankie/compare/v1.0.7...v1.0.8
[1.0.7]: https://github.com/codybrom/blankie/compare/v1.0.6...v1.0.7
[1.0.6]: https://github.com/codybrom/blankie/compare/v1.0.5...v1.0.6
[1.0.5]: https://github.com/codybrom/blankie/compare/v1.0.4...v1.0.5
[1.0.4]: https://github.com/codybrom/blankie/compare/v1.0.3...v1.0.4
[1.0.3]: https://github.com/codybrom/blankie/compare/v1.0.2...v1.0.3
[1.0.2]: https://github.com/codybrom/blankie/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/codybrom/blankie/compare/v1.0.0-alpha...v1.0.1
[1.0.0-alpha]: https://github.com/codybrom/blankie/releases/tag/v1.0.0-alpha
