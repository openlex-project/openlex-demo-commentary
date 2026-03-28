# openlex-demo-commentary

Demo commentary repository for [OpenLex](https://github.com/openlex-project/openlex) — a GDPR commentary with margin numbers, footnotes, CSL citations, and cross-references to law provisions.

## What's in this repo

### Content (manually authored)

| File/Directory | Purpose |
|---|---|
| `meta.yaml` | Book metadata (title, editors, license, numbering scheme, CSL style) |
| `toc.yaml` | Table of contents with provision mappings and author attribution |
| `references.yaml` | Bibliography in CSL-JSON format |
| `content/*.md` | Commentary text in Pandoc-flavor Markdown (German) |
| `content/en/*.md` | English translations |

### PDF pipeline

| File/Directory | Purpose |
|---|---|
| `Makefile` | Build orchestration — derives input files from `toc.yaml` |
| `pandoc.yaml` | Pandoc defaults (XeLaTeX output, filters, fonts) |
| `jura.csl` | Citation Style Language file for legal citations |
| `pandoc/filters/` | Lua filters for margin numbers, cross-references, glossary, etc. |
| `pandoc/fonts/` | Embedded fonts for PDF output |
| `pandoc/templates/` | LaTeX template and style |
| `.github/workflows/build-pdf.yml` | CI workflow — builds PDF on push, uploads as artifact |

## Content structure

Each commentary entry in `content/` is a Markdown file with:

- **Margin numbers** — `@1`, `@2`, ... for pinpoint citations
- **Footnotes** — standard Pandoc footnotes with CSL citations
- **Cross-references** — `{@art-1/5}` links to margin number 5 in art-1
- **Provision mappings** — `provisions: [1, 2]` in `toc.yaml` links the commentary to DSGVO articles 1 and 2

The `toc.yaml` is the single source of truth for both the OpenLex frontend and the PDF pipeline.

## Provision cross-references

The `provisions` field in `toc.yaml` creates bidirectional links between this commentary and the [openlex-demo-law](https://github.com/openlex-project/openlex-demo-law) repository. When a user views DSGVO Art. 5 on OpenLex, they see a link to the corresponding commentary entry, and vice versa.

The `comments_on: "dsgvo"` field in `meta.yaml` tells OpenLex which law this commentary refers to.

## Building the PDF

Requires [Pandoc](https://pandoc.org/) ≥ 3.0, TeX Live (XeLaTeX), and [yq](https://github.com/mikefarah/yq):

```bash
make pdf          # → output/book.pdf
make clean        # remove build artifacts
```

The GitHub Actions workflow builds the PDF automatically on every push to `main` and uploads it as a build artifact.

## Default locale

The default locale is **German (de)**. English translations are available in `content/en/`.

## License

Content: CC-BY-SA-4.0.
Code/Configuration: AGPL-3.0 — see [LICENSE](LICENSE).

Part of the [OpenLex](https://github.com/openlex-project/openlex) project.
