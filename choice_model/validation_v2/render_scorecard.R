# Render results/validation_scorecard.csv to a standalone HTML page.
# The CSV is the single source of truth; rerun this after any test updates it.
# Usage: Rscript choice_model/validation_v2/render_scorecard.R [out.html]
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
out <- if (length(args)) args[1] else "validation_scorecard.html"
d <- fread("results/validation_scorecard.csv", colClasses = "character")
stopifnot(!anyDuplicated(d$test_id))

esc <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE); x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE); gsub("\"", "&quot;", x, fixed = TRUE)
}
# Verdict words map to five display classes; the word itself is always printed.
vclass <- function(v) fcase(
  v == "pass", "ok",
  v %in% c("fail", "fail high", "fail low"), "bad",
  v %in% c("inconclusive", "indeterminate", "mixed", "explained"), "mid",
  v %in% c("diagnostic", "fitted", "ungraded", "pending"), "info",
  default = "none")
known <- c("pass", "fail", "fail high", "fail low", "inconclusive", "indeterminate", "mixed", "explained",
           "diagnostic", "fitted", "ungraded", "pending", "not run", "not applicable")
bad_words <- setdiff(unique(c(d$v0110_verdict, d$v02_verdict)), known)
if (length(bad_words)) stop("Unknown verdict words: ", paste(bad_words, collapse = ", "))

families <- list(
  baseline_levels = c("Baseline levels", "Does the calibrated starting population match reality on things the model was not calibrated to?"),
  cross_section_behavior = c("Behavior in today's cross-section", "Do differences across people in one year line up with the model's responses?"),
  literature_elasticity = c("Literature elasticities", "Do the model's price responses match published estimates? Rows marked fitted were used to set parameters."),
  real_world_backcast = c("Real-world backcasts", "Can the model reproduce what happened when actual policy changed?"),
  prospective = c("Prospective forecasts", "Forecasts frozen before the outcome data exist."),
  peer_model = c("Peer models", "How do the model's policy scores compare with CBO and other modelers?"))
stopifnot(all(d$family %in% names(families)))

counts <- function(col) {
  g <- fcase(d[[col]] == "pass", "Pass", d[[col]] %in% c("fail", "fail high", "fail low"), "Fail",
             d[[col]] %in% c("inconclusive", "indeterminate", "mixed", "explained"), "Inconclusive, mixed or explained",
             d[[col]] %in% c("diagnostic", "fitted", "ungraded"), "Diagnostic, fitted or ungraded",
             d[[col]] == "pending", "Pending outcome data", default = "Not run")
  table(factor(g, levels = c("Pass", "Fail", "Inconclusive, mixed or explained", "Diagnostic, fitted or ungraded",
                             "Pending outcome data", "Not run")))
}
c1 <- counts("v0110_verdict"); c2 <- counts("v02_verdict")
summary_rows <- paste0("<tr><th scope=\"row\">", names(c1), "</th><td>", as.integer(c1), "</td><td>", as.integer(c2), "</td></tr>",
                       collapse = "\n")

# A "not run" cell prints only the verdict word; the detail would repeat it.
verdict_cell <- function(v, detail, label) {
  show_detail <- nzchar(detail) & !(v %in% c("not run", "not applicable")) & !grepl("^not run", detail)
  paste0("<td class=\"v\" data-label=\"", label, "\"><span class=\"vw ", vclass(v), "\">", esc(v), "</span>",
         ifelse(show_detail, paste0("<span class=\"vd\">", esc(detail), "</span>"), ""), "</td>")
}
row_html <- function(r) {
  paste0("<tr data-v0110=\"", vclass(r$v0110_verdict), "\" data-v02=\"", vclass(r$v02_verdict), "\">",
         "<td class=\"t\"><span class=\"tn\">", esc(r$test_name), "</span><span class=\"tw\">", esc(r$what_it_tests), "</span></td>",
         "<td class=\"c\" data-label=\"Outside comparison\">", esc(r$comparator), "</td>",
         "<td class=\"h\" data-label=\"Held out\">", esc(r$held_out), "</td>",
         verdict_cell(r$v0110_verdict, r$v0110_detail, "v0.1.10"), verdict_cell(r$v02_verdict, r$v02_detail, "v0.2"),
         "<td class=\"s\"><code>", esc(sub("^docs/research/results/", "", r$source_memo)), "</code></td></tr>")
}
sections <- vapply(names(families), function(f) {
  x <- d[family == f]
  if (!nrow(x)) return("")
  body <- paste(vapply(seq_len(nrow(x)), function(i) row_html(x[i]), ""), collapse = "\n")
  paste0("<section><h2>", families[[f]][1], "</h2><p class=\"lede\">", families[[f]][2], "</p>",
         "<div class=\"wrap\"><table><thead><tr><th>Test</th><th>Outside comparison</th><th>Held out</th>",
         "<th>v0.1.10</th><th>v0.2</th><th>Source</th></tr></thead><tbody>\n", body, "\n</tbody></table></div></section>")
}, "")

html <- paste0('<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>PROMPT validation scorecard</title>
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Jost:wght@400;500;600&family=Newsreader:opsz,wght@6..72,500;6..72,600&display=swap" rel="stylesheet">
<style>
:root{--bg:#fff;--wash:#f2f6f6;--tint:#e3f0f1;--ink:#16191d;--muted:#4e5c5e;--rule:#d2dfe0;--teal:#0f5c66;--amber:#d55e00;--pewter:#8b95a0}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.5 Jost,Helvetica,Arial,sans-serif;font-variant-numeric:tabular-nums}
main{max-width:1240px;margin:0 auto;padding:40px 24px 64px}
h1,h2{font-family:Newsreader,Georgia,serif;font-weight:600;line-height:1.2}
h1{font-size:34px;margin:0 0 8px}
h2{font-size:23px;margin:48px 0 4px}
.intro{max-width:720px;color:var(--ink)}
.intro p{margin:0 0 12px}
.lede{margin:0 0 14px;color:var(--muted);max-width:760px}
.top{display:flex;flex-wrap:wrap;gap:40px;align-items:flex-start;margin-top:24px}
.sum{border-collapse:collapse;min-width:380px}
.sum th,.sum td{padding:5px 14px 5px 0;text-align:left}
.sum td{text-align:right;font-weight:600}
.sum thead th{border-bottom:1.5px solid var(--ink);font-weight:600}
.sum tbody tr:last-child th,.sum tbody tr:last-child td{border-bottom:2px solid var(--ink)}
.key{max-width:520px;color:var(--muted);margin:0}
.key dt{font-weight:600;color:var(--ink);float:left;clear:left;width:118px}
.key dd{margin:0 0 6px 118px}
.key dt.ok{color:var(--teal)}
.key dt.bad{color:var(--amber)}
.key dt.info{color:var(--muted)}
label{font-weight:500;margin-right:8px}
select{font:inherit;padding:6px 8px;border:1px solid var(--muted);border-radius:3px;background:#fff;color:var(--ink)}
select:focus-visible{outline:2px solid var(--teal);outline-offset:2px}
.filter{margin-top:28px}
.wrap{overflow-x:auto}
table{border-collapse:collapse}
.callout{border-left:3px solid var(--teal);padding:10px 16px;background:var(--wash);margin-top:14px}.callout a{color:var(--teal)}
section table{width:100%;border-top:2px solid var(--ink);border-bottom:2px solid var(--ink)}
section th{text-align:left;font-weight:600;padding:8px 12px 8px 0;border-bottom:1.5px solid var(--ink);white-space:nowrap}
section td{vertical-align:top;padding:10px 12px 10px 0}
section tbody tr+tr td{border-top:1px solid var(--rule)}
td.t{width:26%}
.tn{display:block;font-weight:600}
.tw{display:block;color:var(--muted);font-size:14px}
td.c{width:17%;font-size:14px}
td.h{width:6%;font-size:14px;color:var(--muted)}
td.v{width:19%;font-size:14px}
.vw{display:block;font-weight:600}
.vd{display:block;color:var(--muted)}
.ok{color:var(--teal)}
.bad{color:var(--amber)}
.mid{color:var(--ink)}
.info{color:var(--muted)}
.none{color:var(--pewter);font-weight:500}
td.s{width:12%}
code{font:12px/1.4 ui-monospace,Menlo,monospace;color:var(--muted);word-break:break-all}
footer{margin-top:48px;color:var(--muted);max-width:820px;font-size:14px}
tr.hide{display:none}
@media (max-width:760px){
main{padding:24px 16px 48px}h1{font-size:28px}
.sum{min-width:0;width:100%}.key dt{width:96px}.key dd{margin-left:96px}
code{word-break:break-all}
section thead{display:none}
section table,section tbody,section tr,section td{display:block;width:auto !important}
section tbody tr{padding:12px 0}
section tbody tr+tr td{border-top:none}
section tbody tr+tr{border-top:1px solid var(--rule)}
section td{padding:3px 0}
section td[data-label]::before{content:attr(data-label);display:block;font-weight:500;color:var(--muted);font-size:13px}
section td.s{display:none}
}
</style></head><body><main>
<h1>PROMPT validation scorecard</h1>
<div class="intro">
<p>Every test the project has run against outside data or peer models, with the verdict for the archived v0.1.10 model and for v0.2 under its locked configuration. A test that has not been run on a version says <strong>not run</strong>. Nothing is carried over from one version to the other.</p>
<p>Updated ', format(Sys.Date(), "%B %e, %Y"), ' from <code>results/validation_scorecard.csv</code>. Verdicts follow each test&rsquo;s registered rule. Rows marked held out were never used to set parameters.</p>
<p class="callout"><strong>What the misses mean (December 11 diagnostics, exploratory).</strong> The 2026 expiration and 2018 silver-loading misses share one cause. v0.2 responds to price about as much as the two studies it was fit to, and those studies are several times more price sensitive than 2026 enrollees were. In the model, an uninsured person pays about 8% of their medical bills in every health state, so no plan is worth more than going uninsured on its own terms; calibration constants hold enrollment up, and a price rise tips people out. In 2026, people mostly switched from silver to bronze and gold; the model sends them to uninsured. Premium feedback and the 2026 price path are ruled out. See the <a href="prompt_v0110_vs_v02.html#question">Current question tab</a> and the <a href="docs/research/results/expiration_mechanisms_2026-12-11.md">mechanisms memo</a>.</p>
</div>
<div class="top">
<table class="sum"><thead><tr><th>Verdicts</th><th>v0.1.10</th><th>v0.2</th></tr></thead><tbody>
', summary_rows, '
</tbody></table>
<dl class="key">
<dt class="ok">pass</dt><dd>Inside the registered band.</dd>
<dt class="bad">fail</dt><dd>Wholly outside it; high or low says which side.</dd>
<dt>inconclusive</dt><dd>The interval straddles the band edge, or the data cannot settle it. Mixed means some parts pass and some fail.</dd>
<dt class="info">diagnostic</dt><dd>Reported for understanding with no verdict. Fitted means the number was used to set parameters.</dd>
</dl>
</div>
<div class="filter"><label for="f">Show</label><select id="f">
<option value="all">All tests</option><option value="both">Tests run on both versions</option>
<option value="v02">Tests run on v0.2</option><option value="gap">Tests not yet run on v0.2</option></select></div>
', paste(sections, collapse = "\n"), '
<footer><p>v0.1.10 is the archived d72 model (tag <code>archive/v0.1.10-d72</code>). v0.2 is the locked D82a configuration. The D34 reruns on v0.2 hold employer offers fixed; the v0.1.10 runs let offers respond, so the two columns differ in that respect as well as in the model.</p></footer>
</main>
<script>
(function(){var s=document.getElementById("f");s.addEventListener("change",function(){var v=s.value;
document.querySelectorAll("section tbody tr").forEach(function(r){var a=r.dataset.v0110!=="none",b=r.dataset.v02!=="none";
var show=v==="all"||(v==="both"&&a&&b)||(v==="v02"&&b)||(v==="gap"&&!b);r.classList.toggle("hide",!show);});
document.querySelectorAll("section").forEach(function(sec){var any=sec.querySelector("tbody tr:not(.hide)");sec.style.display=any?"":"none";});});})();
</script></body></html>')
writeLines(html, out)
message("Wrote ", out, " (", nrow(d), " tests)")
