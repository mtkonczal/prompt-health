# t7c extra diagnostics from the saved decomposition (cheap; reads s15_t7c_decomp_fwd.rds)
suppressPackageStartupMessages(library(data.table))
r <- readRDS("choice_model/output/s15_t7c_decomp_fwd.rds"); m <- r$mem; H <- r$hiu
tys <- c("ESI","MCD","MKT","OFF","UN"); for (t in tys) m[[paste0("d_",t)]] <- m[[paste0("s_",t)]] - m[[paste0("b_",t)]]
mh <- merge(m, H[, .(h, fpl_proj, n_pub, n_kids, n_mod, n_heads, W, fw, cr_b, cr_s, newt, wind, obs_alt)], by="h")
NE <- mh[new_elig == TRUE]
cat("Newly eligible persons M:", sum(NE$wgt)/1e6, "\n")
cat("Base predicted coverage among newly eligible persons (M):\n"); print(round(sapply(tys, function(t) sum(NE$wgt*NE[[paste0("b_",t)]]))/1e6,3))
cat("Scenario predicted among newly eligible (M):\n"); print(round(sapply(tys, function(t) sum(NE$wgt*NE[[paste0("s_",t)]]))/1e6,3))
cat("Observed among newly eligible (M):\n"); print(NE[, .(M=sum(wgt)/1e6), by=obs_type], digits=3)
cat("\nChange in coverage, newly-eligible persons only vs everyone else in the HIUs that have a newly eligible member vs other HIUs (M)\n")
mh[, newH := h %in% unique(h[new_elig])]
mh[, grp := fifelse(new_elig, "newly eligible", fifelse(newH, "same HIU, not newly elig.", "other HIUs"))]
print(mh[, c(list(persons_M=sum(wgt)/1e6), setNames(lapply(tys, function(t) sum(wgt*get(paste0("d_",t)))/1e6), paste0("d",tys))), by=grp], digits=3)
cat("\nWithin 'same HIU, not newly eligible': by pub/worker/age\n")
print(mh[grp=="same HIU, not newly elig.", .(persons_M=sum(wgt)/1e6, dUN=sum(wgt*d_UN)/1e6, dESI=sum(wgt*d_ESI)/1e6, dMKT=sum(wgt*d_MKT)/1e6, dMCD=sum(wgt*d_MCD)/1e6),
         by=.(role=fifelse(worker,"worker",fifelse(pub,"pub child/adult",fifelse(A_AGE<19,"nonpub child","other adult"))))], digits=3)
cat("\nUN decline by obs_type x role (M)\n")
mh[, role := fifelse(worker,"worker",fifelse(A_AGE<19,"child","adult"))]
print(dcast(mh[, .(dUN=sum(wgt*d_UN)/1e6), by=.(obs_type, role)], obs_type~role, value.var="dUN", fill=0), digits=3)
cat("\nESI decline by obs_type x role (M)\n")
print(dcast(mh[, .(dESI=sum(wgt*d_ESI)/1e6), by=.(obs_type, role)], obs_type~role, value.var="dESI", fill=0), digits=3)
cat("\nMCD gain by obs_type x pubkids, with obs-type of pub children in HIUs having newly eligible members\n")
pk <- mh[newH == TRUE & pub == TRUE]; cat("pub members in newly-eligible HIUs (M):", sum(pk$wgt)/1e6, "\n")
print(pk[, .(M=sum(wgt)/1e6, bUN=sum(wgt*b_UN)/1e6, bESI=sum(wgt*b_ESI)/1e6, bMCD=sum(wgt*b_MCD)/1e6, sESI=sum(wgt*s_ESI)/1e6, sMCD=sum(wgt*s_MCD)/1e6), by=obs_type], digits=3)
cat("\nAll pub kids (<19) in modeled families (M) and their observed type\n")
print(mh[pub==TRUE & A_AGE<19, .(M=sum(wgt)/1e6), by=obs_type], digits=3)
cat("\nNewly-eligible HIUs share having a pub kid:", sum(H[h %in% mh[new_elig==TRUE, unique(h)] & n_pub>0, W])/sum(H[h %in% mh[new_elig==TRUE, unique(h)], W]), "\n")
# credit per person
cat("\nCredit in policy world per newly eligible person, HIU-average expected credit/(n elig): ($/yr)\n")
ne_h <- mh[, .(ne_n = sum(wgt*new_elig)/1e6), by=h]
H2 <- merge(H, ne_h, by="h"); H2 <- H2[ne_n > 0]
cat("total outlay change in HIUs with newly eligible:", sum(H2$fw*(H2$cr_s-H2$cr_b))/1e9, "B ; in other HIUs:", sum(H[!h %in% H2$h, fw*(cr_s-cr_b)])/1e9, "B\n")
cat("per newly-eligible person:", 1e9*sum(H2$fw*(H2$cr_s-H2$cr_b))/1e6/sum(H2$ne_n), "$ ; per net MKT+OFF gain in all:", 
    1e9*sum(H$fw*(H$cr_s-H$cr_b))/ (sum(mh$wgt*(mh$d_MKT+mh$d_OFF))), "\n")
cat("Credit per newly-eligible person per average gross: mean base21 of those HIUs ($/yr, age-21 benchmark):", weighted.mean(H2$base21 <- H[match(H2$h,H$h),base21], H2$ne_n), "\n")
cat("\nWorker takes SM (self-only + family mkt) share etc: see alt table in report\n")
