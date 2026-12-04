<p align="center">
    <img src=".github/assets/logo.png" alt="Typesetter">
</p>
<p align="center">
    <img src="https://img.shields.io/github/license/typesetterio/typesetter?labelColor=e7e5e4&color=292524" alt="License">
    <img src="https://img.shields.io/packagist/dm/typesetterio/typesetter?labelColor=e7e5e4&color=292524" alt="Packagist">
    <img src="https://img.shields.io/github/actions/workflow/status/typesetterio/typesetter/ci.yml?labelColor=e7e5e4&color=292524" alt="GitHub Workflow Status">
</p>
<p align="center">
    <a href="#demo"><img src=".github/assets/demo-pages.png" width="700" alt="Pages from the Typesetter demo book"></a>
</p>

This is the Typesetter main service. This can be used in your own projects directly if you want. You probably want to head over to [typesetter-cli](https://github.com/typesetterio/typesetter-cli) though.

## Install

This requires PHP 8.4 or above.

`composer require typesetterio/typesetter`

## Usage

Build a `Config` from an array of options, then pass it to `Typesetter::generate()` to get a PDF binary back from MPDF.

Example:

```php
$config = new \Typesetterio\Typesetter\Config([
    'title' => 'Benjamin Button',
    'author' => 'F. Scott Fitzgerald',
    'theme' => 'bb',
    'content' => 'content',

    'toc-enabled' => true,
    'toc-links' => true,
    'toc-header' => 'Table of Contents',
    'toc-levels' => ['H1', 'H2'],
    'toc-attributes' => ['resetpagenum' => 1],

    'footer' => '{PAGENO}',

    'mpdf' => [
        'fontDir' => ['bb/fonts'],
        'fontdata' => [
            'garamond' => ['R' => 'Garamond.ttf', 'B' => 'Garamond-Bold.ttf', 'I' => 'Garamond-Italic.ttf'],
        ],
    ],

    'markdown-extensions' => ['md', 'markdown'],
    'observers' => [
        new \Typesetterio\Typesetter\Observers\DefaultMarkdownConfiguration(),
        new \Typesetterio\Typesetter\Observers\FirstElementInChapterCssClass(),
        new \Typesetterio\Typesetter\Observers\BreakToPageBreak(),
        new \Typesetterio\Typesetter\Observers\Credits(),
    ],
]);

$service = new \Typesetterio\Typesetter\Typesetter();
$pdfContent = $service->generate($config);
file_put_contents('my-pdf.pdf', $pdfContent);
```

`toc-attributes` takes any attribute of mPDF's `<tocpagebreak>` tag. `mpdf` takes any option of the mPDF constructor; `fontDir` and `fontdata` are added to mPDF's bundled fonts.

To learn more, please check out the [documentation](https://typesetter.io). This details configuration, customization, themes and cover generation, observers, listeners and more.

## Demo

`make demo` generates `demo/output.pdf`, a book that exercises the library's features and states on each page what it should look like.

## Development

Requires PHP 8.4 or newer, Composer, `make`, and [zizmor](https://docs.zizmor.sh). `make ci-docker` additionally needs Docker and [act](https://nektosact.com). On macOS, `brew install php composer zizmor act`.

```sh
make install                  # install the dependencies
make ci                       # every check: workflow audit, style, static analysis, tests
make test-php -- --filter=testFoo   # some of the tests; dash flags go after --
make demo                     # generate demo/output.pdf
```

Run `make` to list the available targets.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Credits

This was heavily influenced by the [Ibis](https://github.com/themsaid/ibis) project but is a complete rewrite.

This package stands on the shoulders of giants like [MPDF](https://mpdf.github.io/) and the [League Commonmark](https://commonmark.thephpleague.com/) library.

[Aaron Saray](https://aaronsaray.com) is the primary author and maintainer.
