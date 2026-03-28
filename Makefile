# OpenLex Print Pipeline
# Derives input files from toc.yaml (SSOT)

CONTENT_FILES := $(shell yq '.. | select(has("file")) | .file' toc.yaml | sed 's|^|content/|')

.PHONY: pdf clean

pdf: output/book.pdf

output/book.pdf: $(CONTENT_FILES) pandoc.yaml toc.yaml references.yaml jura.csl
	@mkdir -p output
	pandoc -d pandoc.yaml $(CONTENT_FILES)

clean:
	rm -rf output/
