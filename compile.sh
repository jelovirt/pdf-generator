#!/bin/bash

rm build/generator/*
for f in src/generator/com/elovirta/pdf/{common,pdf2}/*.xsl; do
  file=${f##*/}
  base=${file%%.*}
  echo $base
  xslt3 "-xsl:${f}" "-export:build/generator/${base}.sef.json" -nogo
done
