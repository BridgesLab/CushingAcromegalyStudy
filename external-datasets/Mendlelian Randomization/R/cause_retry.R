# CAUSE refit for pairs whose parameter estimation did not converge (added 2026-11-28).
#
# est_cause_params() alternates between rho and the mixture weights for n_iter rounds (default 20).
# For very highly genetically correlated pairs (neuroticism <-> MDD, rg ~ 0.7) 20 rounds is not
# enough and cause() then refuses the estimates ("parameter estimates ... did not converge").
#
# run_cause_retry() is run_cause() with only that one argument changed. It is built from
# run_cause()'s own body rather than copied, so the two cannot drift apart, and run_cause() itself
# is untouched (editing it would invalidate every CAUSE fit in the Great Lakes store).

# Return `fun` with n_iter = n_iter added to its single cause::est_cause_params() call.
with_cause_n_iter <- function(fun, n_iter) {
  n_patched <- 0L
  patch <- function(e) {
    if (!is.call(e)) return(e)
    if (identical(e[[1]], quote(cause::est_cause_params))) {
      n_patched <<- n_patched + 1L
      e$n_iter <- n_iter
      return(e)
    }
    # Recurse into sub-calls only: symbols, constants and empty arguments (x[i, ]) stay as they are.
    for (i in seq_along(e)[-1]) if (is.call(e[[i]])) e[[i]] <- patch(e[[i]])
    e
  }
  body(fun) <- patch(body(fun))
  if (n_patched != 1L) stop("expected one cause::est_cause_params() call, found ", n_patched)
  fun
}

run_cause_retry <- function(g_exp, g_out, assoc_id, exposure, outcome, hm3, n_exp, n_out, bfile, plink2,
                            cfg, flags, seed, n_iter) {
  f <- with_cause_n_iter(run_cause, n_iter)
  out <- f(g_exp, g_out, assoc_id, exposure, outcome, hm3, n_exp, n_out, bfile, plink2, cfg, flags, seed)
  out$rows$cause_note <- sprintf("refit with est_cause_params(n_iter = %d); default 20 did not converge", n_iter)
  out
}
