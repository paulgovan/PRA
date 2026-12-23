# Cost Performance Index (CPI).

Calculates the Cost Performance Index (CPI) of work completed based on
the Earned Value (EV) and Actual Cost (AC).

## Usage

``` r
cpi(ev, ac)
```

## Arguments

- ev:

  Earned Value.

- ac:

  Actual Cost.

## Value

The function returns the Cost Performance Index (CPI) of work completed.

## References

Damnjanovic, Ivan, and Kenneth Reinschmidt. Data analytics for
engineering and construction project risk management. No. 172534. Cham,
Switzerland: Springer, 2020.

## See also

[`pv`](https://paulgovan.github.io/PRA/reference/pv.md),
[`ev`](https://paulgovan.github.io/PRA/reference/ev.md),
[`ac`](https://paulgovan.github.io/PRA/reference/ac.md),
[`sv`](https://paulgovan.github.io/PRA/reference/sv.md),
[`cv`](https://paulgovan.github.io/PRA/reference/cv.md),
[`spi`](https://paulgovan.github.io/PRA/reference/spi.md),
[`eac`](https://paulgovan.github.io/PRA/reference/eac.md). For the same
measure from a project schedule, use
[`earned_value`](https://paulgovan.github.io/PRA/reference/earned_value.md).

## Examples

``` r
# Set the BAC and actual % complete for an example project.
bac <- 100000
actual_per_complete <- 0.35

# Calcualte the EV
ev <- ev(bac, actual_per_complete)

# Set the actual costs and current time period and calculate the AC.
actual_costs <- c(9000, 18000, 36000, 70000, 100000)
time_period <- 3
ac <- ac(actual_costs, time_period)

# Calculate the CPI and print the results.
cpi <- cpi(ev, ac)
cat("Cost Performance Index (CPI):", cpi, "\n")
#> Cost Performance Index (CPI): 0.9722222 
```
