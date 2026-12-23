# Predict from a sigmoidal model fit.

Predicts from the fitted object alone, optionally with confidence
bounds. The model type and the name of the time column are recovered
from the fit.

## Usage

``` r
# S3 method for class 'pra_sigmoidal_fit'
predict(object, newdata = NULL, conf_level = NULL, ...)
```

## Arguments

- object:

  An object of class `"pra_sigmoidal_fit"` returned by
  [`fit_sigmoidal()`](https://paulgovan.github.io/PRA/reference/fit_sigmoidal.md).

- newdata:

  Optional data frame or list of new time values. The column may have
  the name used in
  [`fit_sigmoidal()`](https://paulgovan.github.io/PRA/reference/fit_sigmoidal.md)
  or be called `x`; if both are present the original name is used. If
  omitted, predictions are made at the observed time values.

- conf_level:

  Confidence level for the bounds, for example `0.95`. If `NULL`
  (default), no bounds are computed.

- ...:

  Additional arguments (not used).

## Value

If `conf_level` is `NULL`, a numeric vector of predictions. Otherwise a
data frame with columns `x`, `pred`, `lwr` and `upr`, as returned by
[`predict_sigmoidal()`](https://paulgovan.github.io/PRA/reference/predict_sigmoidal.md).

## See also

[`predict_sigmoidal()`](https://paulgovan.github.io/PRA/reference/predict_sigmoidal.md),
which takes the model type explicitly.

## Examples

``` r
data <- data.frame(time = 1:10, completion = c(
  5, 15, 40, 60, 70, 75, 80, 85, 90, 95
))
fit <- fit_sigmoidal(data, "time", "completion", "logistic")
predict(fit, data.frame(time = 11:12))
#> [1] 87.83515 87.88365
predict(fit, data.frame(time = 11:12), conf_level = 0.95)
#>    x     pred      lwr      upr
#> 1 11 87.83515 81.12341 94.54689
#> 2 12 87.88365 81.09970 94.66759
```
