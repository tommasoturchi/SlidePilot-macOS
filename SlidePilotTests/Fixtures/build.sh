#!/bin/sh
# Builds the PDFs, which the tests read the page labels of. Needs pdflatex with Beamer, and Typst.
# The PDFs are committed, so that the tests don't need these tools.
set -e
cd "$(dirname "$0")"
for name in beamer-overlays beamer-notes-right beamer-stack hyperref-alph pagelabels-ranges pagelabels-mixed; do
    pdflatex -interaction=nonstopmode -halt-on-error "$name.tex" > /dev/null
    pdflatex -interaction=nonstopmode -halt-on-error "$name.tex" > /dev/null
done
typst compile typst-labels.typ typst-labels.pdf
rm -f ./*.aux ./*.log ./*.nav ./*.out ./*.snm ./*.toc
