# Print a DSM object.

Print a DSM object.

## Usage

``` r
# S3 method for class 'dsm'
print(x, ...)
```

## Arguments

- x:

  A `dsm` object returned by
  [`parent_dsm()`](https://paulgovan.github.io/PRA/reference/parent_dsm.md)
  or
  [`grandparent_dsm()`](https://paulgovan.github.io/PRA/reference/grandparent_dsm.md).

- ...:

  Additional arguments passed to
  [`print.default()`](https://rdrr.io/r/base/print.default.html).

## Value

Invisibly returns `x`.

## Examples

``` r
S <- matrix(c(1, 1, 0, 0, 1, 1), nrow = 2, byrow = TRUE)
colnames(S) <- c("Design", "Build", "Test")
print(parent_dsm(S))
#> Resource-based 'Parent' Design Structure Matrix
#> Tasks: 3  Resources: 2
#> 
#>        Design Build Test
#> Design      1     1    0
#> Build       1     2    1
#> Test        0     1    1
```
