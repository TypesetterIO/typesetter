# CLAUDE.md

`typesetterio/typesetter`: a PHP library that turns a directory of Markdown into a PDF ebook with league/commonmark and mPDF. Consumed by `../typesetter-cli`, documented in `../typesetter.io/docs.html`.

## Commands

Run every project command through `make`. `make help` lists the targets. A command needed regularly that has no target gets one added to the `Makefile`.

```sh
make ci                       # zizmor, PHP CS Fixer check, PHPStan, PHPUnit, in order
make lint                     # lint-github (zizmor) and lint-php (PHP CS Fixer check)
make lint-fix                 # PHP CS Fixer rewrites files
make analyze                  # PHPStan
make test-php tests/Unit/ConfigTest.php
make test-php -- --filter=testMissingThemeFileThrowsException
make coverage                 # HTML report in coverage/, needs Xdebug
make demo                     # writes demo/output.pdf (gitignored)
make ci-docker PHP_VERSION=8.4   # the CI workflow in Docker via act
```

Run `make ci` once, when a task is done. It does not run CI's `composer validate --strict` or `composer audit`. `make lint-github` runs zizmor from the image pinned in `.tools/compose.yaml`, so it needs Docker. It runs offline unless `GH_TOKEN` is set.

Passing arguments to `test-php`:
- Dash flags go after `--`: `make test-php -- --filter=testFoo`. Without it, make takes the flag as its own.
- A value with spaces, or a word with `=` that does not start with `--`, needs `ARGS="..."`, which wins over positional words: `make test-php ARGS="-d memory_limit=512M"`.
- A `--flag=value` word goes after `--` and is moved to the end of the argument list.

CI (`.github/workflows/ci.yml`): `qa` on PHP 8.5 runs zizmor, `composer validate --strict`, `composer audit`, phpcs, phpstan; `tests` runs PHPUnit on 8.4 and 8.5 with highest dependencies and 8.4 with lowest. `composer.lock` is gitignored, so code must work at the lower bounds in `composer.json`.

## Conventions

- `declare(strict_types=1)` everywhere. PHP CS Fixer: PER-CS plus `declare_strict_types` and `no_unused_imports`, over `src`, `tests`, `demo`.
- PHPStan level 10 over `src`, `tests`, `demo`, with the Mockery extension, no baseline. Suppressions are inline with the identifier and a reason: `// @phpstan-ignore argument.type (Config checked theme.html is readable)`.
- A PHPStan finding for a state no real environment reaches gets an inline suppression, never a guard written for PHPStan.
- Tests cover this library's code, not vendor behavior.
- `stubs/Mpdf.stub` and `stubs/MpdfConfig.stub` type the mPDF members the library touches and its `ConfigVariables`/`FontVariables` defaults. New untyped mPDF access goes into a stub, not a suppression.
- PHPUnit is strict (`stopOnFailure`, `failOn*` for warnings, notices, deprecations, risky, `beStrictAboutOutputDuringTests`). Only deprecations raised from `src` count.
- `CHANGELOG.md`: Keep a Changelog, no dates on version headings. A user-visible change goes under `Unreleased` above `1.0.0`.

## Architecture

`Typesetter::generate(Config): string` (`src/Typesetter.php`) is one linear pipeline returning the PDF binary, firing an event after each step:

1. GFM converter; `markdownEnvironmentInitialized` hook.
2. `new Mpdf($config->mpdf)`; `pdfInitialized` hook. `showImageErrors` is on, so a missing or broken image (including `cover.jpg`) throws `Mpdf\MpdfImageException`.
3. `<theme>/theme.html` written as HTML.
4. Cover: `cover.jpg` full page, else `cover.html`, else a generated title/author page; `coverAdded` hook.
5. PDF outline bookmarks from `toc-levels`, even with `toc-enabled` false.
6. TOC via `<tocpagebreak>` with `toc-header` as the outline label; `toc-attributes` win over the library's. `resetpagenum`, `pagenumstyle`, `suppress` are also pushed into `PageNumSubstitutions` because mPDF drops them when the TOC starts on an already blank page.
7. Footer when `footer` is non-empty: `SetHTMLFooter` plus the named footer `typesetter-footer` on the base `@page` rule, so pages under theme `@page` rules keep it; `@page toc-page` points at the undefined `typesetter-no-footer`.
8. Content: `content` (recursive, filtered by `markdown-extensions` and `content-filter`) plus `content-extra` (extension only), sorted by file name, not path. Zero files or a duplicate file name throws `InvalidConfigException`.
9. Each file becomes a `Chapter`; `chapterParsed` hook; written to mPDF.

`testEventsAndObserverHooksFireInOrder` pins this order.

**`Config`** (`readonly`) takes exactly these kebab-case keys: `theme`, `content`, `content-filter`, `content-extra`, `title`, `author`, `toc-enabled`, `toc-links`, `toc-header`, `toc-levels`, `toc-attributes`, `footer`, `mpdf`, `markdown-extensions`, `observers`. It validates eagerly and throws `InvalidConfigException` for an unknown key, unreadable `theme.html`, missing `content`/`content-extra` directory, a `toc-levels` that is not a non-empty unique list of `H1`-`H6`, an `mpdf` option unknown to mPDF's constructor, `ConfigVariables`, or `FontVariables`, or a non-`Observer` in `observers`. `observers` defaults to `[new DefaultMarkdownConfiguration()]`; passing it replaces the default. `mpdf` merges over the library defaults; `fontDir` and `fontdata` append to mPDF's bundled fonts.

**Two extension mechanisms, intentionally different:**
- Observers (`Contracts\Observer`, base `Observers\Observer` with no-op hooks) come from config and may mutate state. `ObserverCollection` fans each hook out in list order.
- Events (`src/Events/`, twelve payload-less classes implementing `Contracts\Event`) are fire-and-forget, registered with `Typesetter::listen($eventClass, callable)`, which throws `InvalidListenerException` for a class that does not implement `Event`. The CLI uses them only for progress output.

**DOM helpers** on `Observers\Observer`: `getHtmlDocument(Chapter)` parses with `Dom\HTMLDocument::createFromString()` (chapter elements are the children of `body`); `setHtmlFromDocument()` writes `body->innerHTML` back. Never use legacy `DOMDocument::saveHTML()`: it minimizes boolean attributes to bare `checked`, and mPDF only reads `name="value"`, so task-list checkboxes render empty. The parser moves comments before the first element out of `body`, so a rewrite drops them.

**Bundled observers:** `DefaultMarkdownConfiguration` (attributes, front matter, tempest/highlight fences as `<pre data-lang="..." class="notranslate">` with `hl-*` spans and no inner `<code>`; `data-lang` is the highlighter's name for the language, so a `typescript` fence gets `ts`, and no or an unknown language gets `txt`), `FirstElementInChapterCssClass`, `BreakToPageBreak`, `Credits`.

**Themes:** a directory with required `theme.html` and optional `cover.jpg` or `cover.html`. Output hooks a theme styles: `@page toc-page`, `h1#toc-header`, `footer.footer`, `.chapter-beginning`, `.credits-box`, `pre[data-lang]`, `hl-*`.

## Tests and demo

- Fixture books in `tests/data/`; vfsStream for unreadable files. To search rendered text in PDF bytes, a test passes `'mpdf' => ['mode' => 'c']` and calls `SetCompression(false)` from an anonymous observer's `pdfInitialized()`.
- `demo/run.php` uses every config key, bundled observer, and event, plus custom fonts from `demo/theme/fonts/`. Each page states what it should look like.

## Cross-repo contract

A book's `config.php` in the CLI is passed straight to `new Config(...)`. Config keys and defaults, observer classes and constructor arguments, event classes, theme file names, and the theme hooks above are shared with `../typesetter-cli/stubs/config.php`, `../typesetter-cli/stubs/theme.html`, `../typesetter-cli/app/Commands/GenerateCommand.php`, `../typesetter.io/docs.html`, and `demo/run.php` and `README.md` here. A change to one means checking all of them.
