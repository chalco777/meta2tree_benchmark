#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

THREADS="24"
out="avg_readlen_human_vs_rest.tsv"
printf "sample\tgroup\tn_reads\tavg_len\n" > "$out"
for bam in *_vs_human.bam; do
  sample="${bam%.bam}"

  samtools view -@ "$THREADS" "$bam" \
  | awk -v OFS="\t" -v s="$sample" '
      {
        flag = $2; seq = $10; # we get the flag field and the complete sequence field
        if (seq == "*" || seq == "") next;         # solo usamos SEQ, this may discard secundary reads!!
        len = length(seq); #get the read length

        if (and(flag, 4)) {                         # if its unmapped, then add to un_n and un_s, to later get the average
          un_n++; un_s += len; next
        }

        # mapped reads
        if (and(flag,256) || and(flag,2048)) {      # if its not a primary alingment or is a supplementary
          ss_n++; ss_s += len
        } else {                                     # the other option is that its a primary alignment
          pri_n++; pri_s += len
        }
      }
      END{
        if (pri_n>0) printf("%s\thuman_mapped_primary\t%d\t%.2f\n", s, pri_n, pri_s/pri_n);
        else         printf("%s\thuman_mapped_primary\t0\tNA\n", s);

        if (ss_n>0)  printf("%s\thuman_mapped_sec_supp\t%d\t%.2f\n", s, ss_n, ss_s/ss_n);
        else         printf("%s\thuman_mapped_sec_supp\t0\tNA\n", s);

        if (un_n>0)  printf("%s\tnonhuman_unmapped\t%d\t%.2f\n", s, un_n, un_s/un_n);
        else         printf("%s\tnonhuman_unmapped\t0\tNA\n", s);
      }
    ' >> "$out"
done

