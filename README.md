# SlidePilot+

<p align="center">
  <img width=120 src="Icon/AppIcon.svg"/>
</p>
<p align="center">
  <strong>PDF presentation tool for macOS that plays the videos and GIFs in your Typst slides 🖥</strong>
</p>

This is a personal fork of [SlidePilot](https://github.com/SlidePilot/SlidePilot-macOS) by Pascal Braband. It keeps everything SlidePilot does, such as the presenter display, notes, timer, drawing and pointer, and adds:

- **Videos and GIFs from Typst.** Media embedded with the [presio](https://typst.app/universe/package/presio) package play right on the slide.
- **2D navigation.** As in reveal.js, slides can stack below a main slide. The structure comes from the page labels of the PDF, e.g. 4a and 4b below slide 4.
- **No cursor during the presentation.** In the fullscreen presentation window the mouse cursor hides after 2 seconds without moving. It stays visible while the pointer is shown.
- **A new app icon**, drawn as an SVG in [`Icon/`](Icon).

The cursor hiding was inspired by the [tce/SlidePilot-macOS](https://github.com/tce/SlidePilot-macOS) fork.

## Videos and GIFs in Typst slides

PDF files can't play videos by themselves. presio solves this by attaching each media file to the PDF together with its position on the slide, and SlidePilot reads these attachments and plays them over the slide. Other PDF viewers show the placeholder instead.

presio needs Typst 0.15 or later.

```typst
#import "@preview/presio:0.2.3": media

// Starts playing when the slide appears and loops
#media(path("demo.mp4"), width: 60%, placeholder: image("poster.png", width: 100%))

// Waits for a click and plays once
#media(path("demo.mp4"), width: 60%, autoplay: false, loop: false)

// GIFs work the same way
#media(path("spinner.gif"), width: 3cm, placeholder: image("spinner.gif", width: 3cm))
```

How the media behaves in SlidePilot:

- Media only plays on the current slide. Thumbnails, the next-slide preview and the notes show the placeholder.
- The presenter display and the presentation window share one player for each video and GIF, so pausing it on one screen pauses it on the other. Videos have the usual playback controls, and clicking a GIF plays or pauses it.
- When the same media is on consecutive pages, for example on overlay steps, it keeps playing instead of restarting.
- The arrow keys and Page Up/Down change slides even after you click a video.
- The `autoplay` and `loop` options of presio are respected for videos and GIFs.
- Videos need a format macOS can play, such as MP4 or MOV with H.264 or HEVC. WebM isn't supported, and YouTube and Vimeo links aren't played. For these, the slide shows its placeholder.

Movies inserted with `\movie` from the LaTeX `multimedia` package, as used with Beamer, play the same way. The file can be next to the PDF (spaces in its name are fine), at an absolute path, on the web, or stored in the PDF, and the `autostart`, `loop` and `repeat` options are respected, e.g. `\movie[autostart,loop]{poster}{demo.mp4}`.

## 2D navigation

Main slides run from left to right, and slides stack downwards below them. The build steps of a slide, such as Beamer overlays, stay inside it. SlidePilot reads this structure from the page labels of the PDF:

- A label with a sub-index stacks the page below its main slide: `4a`, `4-a`, `4-1` and `4.1` all stack below slide 4. Slide 4 itself is optional, a stack may start at `4a`.
- Consecutive pages with the same label are the steps of one slide.
- Any other label, such as `i`, `A-1` or `Backup`, is a main slide of its own. So is a label that appears again later, e.g. in a recap.

A deck without stacks behaves exactly as before. [Numbering the pages](#numbering-the-pages) shows how to label the pages in LaTeX, Beamer, Typst or any other PDF.

Keys in a deck with stacks:

| Key | Moves to |
| --- | --- |
| → and ← | The next or previous step, otherwise the next or previous main slide |
| ↓ and ↑ | The next or previous step, otherwise the slide below or above. Nothing at the bottom or top of a stack |
| Shift with an arrow key | The same slide, but skipping the remaining steps |
| Space, Return, Page Down | The next page, in the order of the PDF |
| Backspace, Page Up | The previous page |
| Home and End | The first and last page |
| ⌥⌘G | A slide by its label (e.g. `4b`) or page number |

Space, Return, Backspace, Home and End also work in decks without stacks.

The presenter display shows the position of the current slide and a minimap of the deck between the timer and the clock. Click a cell of the minimap to show that slide. When the next page isn't where the next main slide starts, the preview shows both. The navigator (O) shows all slides as a grid, with stacks from top to bottom and the steps of a slide behind one thumbnail.

To give a deck a structure its labels don't have, right-click a thumbnail in the navigator: stack it below the previous slide, merge it with the previous slide as a step, or split it again. SlidePilot stores this next to the PDF in `<name>-slidemap.json` and ignores it once the PDF changes.

Notes in a deck with stacks:

- The steps of a slide share its notes. A step without notes of its own shows the notes of the slide's first step, and typing there edits them.
- A column can have notes of its own, shown above the notes of every slide in it.
- The notes file keeps the notes of a column in a section of its own (`#SLIDEPILOT-NOTES-COLUMN-SEPARATOR#`), right before the section of the column's first page. Older versions of SlidePilot show this section as part of the previous page's notes.
- The remote shows the notes of the column, followed by the notes of the slide.

In the General preferences, 2D navigation can be turned off, and the arrow keys can move in the order of the PDF, for clickers that send arrow keys. Another option slides the next slide in from the side it lies on, on the presentation screen.

### Numbering the pages

A PDF can give each page a label, which viewers like Preview show instead of the page number. Each recipe below labels the slides after slide 4 as 4a and 4b, so that they stack below it, and continues with 5.

**LaTeX** with hyperref, which writes `\thepage` as the label:

```latex
\usepackage{hyperref}

% Slides 1 to 4
\clearpage
\renewcommand{\thepage}{4\alph{page}}
\setcounter{page}{1}
% Slides 4a and 4b
\clearpage
\renewcommand{\thepage}{\arabic{page}}
\setcounter{page}{5}
% Slides 5 and on
```

**Beamer** labels every page with its frame number, so the overlays of a frame become steps by themselves. For a stack, add this environment to the preamble. The frame number in the footline then shows 4a and 4b too.

```latex
\makeatletter
\newenvironment{stack}{%
  \edef\stack@main{\the\c@framenumber}%
  \def\insertframenumber{\stack@main\@alph{\numexpr\c@framenumber-\stack@main\relax}}%
}{%
  \global\c@framenumber=\stack@main\relax
}
\makeatother
```

Then put the frames that go below a frame into it:

```latex
\begin{frame}{Results}...\end{frame}    % 4
\begin{stack}
  \begin{frame}{Details}...\end{frame}  % 4a
  \begin{frame}{More}...\end{frame}     % 4b
\end{stack}
\begin{frame}{Outlook}...\end{frame}    % 5
```

With `\setbeameroption{show notes on second screen}`, choose the same split position in the Notes menu, so that SlidePilot reads the labels of the slides rather than those of the notes.

**Typst**, with a numbering pattern that has a prefix, and the page counter starting again at 1:

```typst
#set page(numbering: "1")
// Slides 1 to 4
#pagebreak()
#set page(numbering: "4a")
#counter(page).update(1)
// Slides 4a and 4b
#pagebreak()
#set page(numbering: "1")
#counter(page).update(5)
// Slides 5 and on
```

**Any PDF**, such as one exported from Keynote or PowerPoint, can get labels with [qpdf](https://qpdf.readthedocs.io). Each range names its first page, a style (`D` for numbers, `a` for letters), the first number and a prefix. For a PDF with 7 pages, this gives the labels 1, 2, 3, 4a, 4b, 5, 6:

```sh
qpdf in.pdf --set-page-labels 1:D 4:a/1/4 6:D/5 -- out.pdf
```

You can also leave the PDF as it is and set the structure by hand in the navigator.

## Installing

SlidePilot+ requires macOS 12 or later. Download the latest `SlidePilot-<version>.zip` from [Releases](https://github.com/tommasoturchi/SlidePilot-macOS/releases), unzip it and move SlidePilot to your Applications folder.

The app isn't signed with an Apple Developer ID, so macOS refuses to open it the first time. Open it anyway from **System Settings › Privacy & Security**. After that, SlidePilot keeps itself up to date from the releases of this repository.

## Building

Open `SlidePilot.xcodeproj` in Xcode and run the `SlidePilot` scheme.

To build a copy for your Applications folder without setting up code signing, run:

```sh
Scripts/release.sh --dry-run
```

The app is then in `build/release/DerivedData/Build/Products/Release`.

## Releasing an update

1. Raise the version (`MARKETING_VERSION`) and the build number (`CURRENT_PROJECT_VERSION`) of the SlidePilot target, and commit.
2. Run `Scripts/release.sh`, optionally with a Markdown file of release notes. It builds the app, signs the archive for Sparkle and publishes a GitHub release with the archive and `appcast.xml`.

Installed copies look for updates in the `appcast.xml` of the latest release, as set by `SUFeedURL` in `SlidePilot/Info.plist`. They only install updates signed with the matching EdDSA key, whose public half is `SUPublicEDKey`.

The private key is in your login keychain, created with `swift Scripts/sparkle.swift key`. **Back it up**, for example in your password manager, because installed copies can't be updated without it. This prints it:

```sh
security find-generic-password -s https://sparkle-project.org -a ed25519 -w
```

### App icon

The icon is drawn in [`Icon/AppIcon.svg`](Icon/AppIcon.svg). After changing it, render all sizes of the app icon set from the repository root:

```sh
swift Icon/render-app-icon.swift
```

## Original SlidePilot

- [Website and downloads](https://www.slidepilotapp.com)
- [Documentation](https://slidepilot.gitbook.io/slidepilot/)
- [Features & Changelog](https://slidepilot.gitbook.io/slidepilot/changelog)

## License

SlidePilot is licensed under the [GNU General Public License v3.0](LICENSE), and so is this fork.
