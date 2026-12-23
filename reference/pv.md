# Planned Value (PV).

Calculates the Planned Value (PV) of work completed based on the Budget
at Completion (BAC) and the planned schedule.

## Usage

``` r
pv(bac, schedule, time_period)
```

## Arguments

- bac:

  Budget at Completion (BAC) (total planned budget).

- schedule:

  Vector of planned work completion (in terms of percentage) at each
  time period.

- time_period:

  Current time period.

## Value

The function returns the Planned Value (PV) of work completed.

## References

Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for
engineering and construction project risk management. No. 172534. Cham,
Switzerland: Springer, 2020.

## See also

[`ev`](https://paulgovan.github.io/PRA/reference/ev.md),
[`ac`](https://paulgovan.github.io/PRA/reference/ac.md),
[`sv`](https://paulgovan.github.io/PRA/reference/sv.md),
[`cv`](https://paulgovan.github.io/PRA/reference/cv.md),
[`spi`](https://paulgovan.github.io/PRA/reference/spi.md),
[`cpi`](https://paulgovan.github.io/PRA/reference/cpi.md),
[`eac`](https://paulgovan.github.io/PRA/reference/eac.md). For the same
measure from a project schedule, use
[`earned_value`](https://paulgovan.github.io/PRA/reference/earned_value.md).

## Examples

``` r
# Set the BAC, schedule, and current time period for a toy project.
bac <- 100000
schedule <- c(0.1, 0.2, 0.4, 0.7, 1.0)
time_period <- 3

# Calculate the PV and print the results.
pv <- pv(bac, schedule, time_period)
cat("Planned Value (PV):", pv, "\n")
#> Planned Value (PV): 40000 
```
