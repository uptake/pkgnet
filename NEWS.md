# Development
## NEW FEATURES

## CHANGES
* Updated the copyright years in the package report footer and vignette template to 2017-2026.

## BUGFIXES
* Fixed `FunctionReporter` failing with `Incompatible join types: x.node (double) and i.V1 (character)` when test coverage is requested via `pkg_path` and covr returns no coverage results (e.g. for R6). Test coverage is now skipped with a warning in that case, and node columns are coerced to character before joining. (#368)

# pkgnet 0.7.0
## NEW FEATURES
* Network visualizations now include a "Size by" dropdown that resizes nodes by any numeric metric in the nodes table, with node area proportional to the value. The default, "none", keeps the uniform node size. RIP Ed. (#169)

## CHANGES
* `FunctionReporter` now detects function calls made in default argument values (e.g. `function(x, y = helper(x))`), for both regular functions and R6 methods. Previously only the function body was parsed, so these dependencies were missing from the network. (#304)

## BUGFIXES
* Fixed runtime error when `FunctionReporter` parses a `do.call()` whose function argument is a string naming a non-syntactic function, such as `do.call("[<-", ...)`. (#335)
* `FunctionReporter` now determines exported functions from the package namespace's export metadata via `getNamespaceExports()` instead of listing the attached `package:<pkg>` environment. Previously, running pkgnet after `devtools::load_all()` marked every function as exported. (#347 Thanks @hughjonesd!)
* `DirectedGraph` now computes `inCloseness` with `mode = "in"`; previously it used `mode = "out"`, making it identical to `outCloseness`. `graphInCloseness` is corrected as well. (#364 Thanks @chenyangsu!)

# pkgnet 0.6.1
## NEW FEATURES

## CHANGES
* Removed commented-out `expect_silent` tests from the test suite. (#342)
* CI now enforces `zizmor` checks on Github Actions workflows, and `codecov` reporting has been dropped. (#346)
* Added `.pre-commit-config.yaml` to `.Rbuildignore` so it is excluded from the built tarball.

## BUGFIXES
* Fixed runtime error when `FunctionReporter` extract edges from a function containing expressions of `externalptr` type. `FunctionReporter` will generally now ignore unknown expression types and instead log a warning. (#344) 

# pkgnet 0.6.0
## NEW FEATURES

## CHANGES
* Replaced `futile.logger` with custom `SimpleLogger` R6 class implementation using only base R. This reduces external dependencies and improves maintainability. (#338)
* Updated minimum `igraph` version requirement from `>= 1.3` to `>= 2.1` to align with modern igraph APIs. (#338)
* Updated deprecated igraph function calls to current API: (#338)
    * `graph.edgelist()` → `graph_from_edgelist()`
    * `neighborhood.size()` → `ego_size()`
    * `hub_score()` / `authority_score()` → `hits_scores()` (unified API)
* Test suite improvements: removed static CSV fixtures for graph measures in favor of structure/behavior validation. Tests are now more maintainable across igraph versions. (#338)
* Added `CLAUDE.md` project documentation file for AI-assisted development tools.

## BUGFIXES
* Moved `rmarkdown::render` interium files to occur within a temp directory, not the installed package directory (#329 Thanks @jcarbaut!)
* Removed `futile.logger` dependency to eliminate potential compatibility issues and reduce maintenance burden. (#338)

# pkgnet 0.5.0
## NEW FEATURES
* `do.call` with the function argument as string will now properly appear on the function reporter.  Previously, this would show as a `do.call` node with a circular reference. (#302)
* `LinkingTo:` package dependencies are now included in the `DependencyReporter` and subsequent HTML report and objects. (#319 Thanks @petergodbert !) 

## CHANGES
* Updated `pkgnet-intro` vignette to include information on the Class Inheritance Reporter and other minor edits.    
* Recursive functions `.parse_function` and `.parse_R6_expression` made tolerant to control statemets like `break` or `next` that would break the recursion. (#322)   
* Excessive warnings removed for custom `vignette_path` param in `CreatePackageVignette()` (#322)    
* Updated R6 class documentation to be in line with current `roxygen2` standards.    

## BUGFIXES
* `CreatePackageReporter()` failing on Windows to build package coverage when `report_path` specified. (#322) 

# pkgnet 0.4.2
## NEW FEATURES
* Node coloring in `DependencyReporter` (#243)

## CHANGES
* Removed LazyData field to accomodate change in CRAN policy. (#289)

## BUGFIXES
* Updated Codecov URL.

# pkgnet 0.4.1

## NEW FEATURES

* `CreatePackageReport()` now outputs an object of new class `PackageReport` (instead of a list of reporters). This object will let you interactively manipulate the included reporter objects to customize the report, and regenerate the report on demand. You can also instantiate and interact with a `PackageReport` object directly without `CreatePackageReport()`.

## CHANGES
* Rounding format within report tables improved.
* Contact information updated throughout the package documentation.
* Appveyor testing configured in order to test windows builds in CI process.
* Package logos were created.  They are available within this repository at `./man/figures`.
* Remove vignettes from CRAN hosted package.  They remain as articles on the website.

## BUGFIXES
* Error handling for erroneous colors within `AbstractGraphReporter$set_plot_node_color_scheme()`. ([#262](https://github.com/uptake/pkgnet/pull/262)
* data.table osx install bug for Travis. ([#251](https://github.com/uptake/pkgnet/pull/251) Thanks @TylerGrantSmith
* Single row data.table handling with R6 report code. ([#263](https://github.com/uptake/pkgnet/pull/263) Thanks @TylerGrantSmith
* Jaccard similarity example in pkgnet-intro vignette. Thanks @marcpaterno

# pkgnet 0.4.0

## NEW FEATURES

* Objects of new `DirectedGraph` class now slot into the `pkg_graph` field of network reporters. These objects encapsulate the graph modeling of networks and have a more expressive set of methods for analysis. Check out the full documentation with `?DirectedGraph`.  ([#181](https://github.com/uptake/pkgnet/pull/181))
    * Use `pkg_graph$node_measures` and `pkg_graph$graph_measures` to respectively calculate node-level and graph-level measures. 
    * Use `pkg_graph$default_node_measures` and `pkg_graph$default_graph_measures` to see the measures calculated by default. 
    * Use `pkg_graph$available_node_measures` and `pkg_graph$available_graph_measures` to see the all supported measures.
    * The igraph object is now instead available at `pkg_graph$igraph`.
* pkgnet now has a [gallery](https://uptake.github.io/pkgnet-gallery/docs/articles/pkgnet-gallery.html)! Check out reports for different packages. We welcome contributions---see [here](https://github.com/uptake/pkgnet-gallery) for instructions on how to add a package to the gallery. 
* New function `CreatePackageVignette` that creates an Rmarkdown HTML vignette version of a pkgnet report. This vignette can be built using knitr and distributed with a package, like any other vignette. Check out [our example](https://uptake.github.io/pkgnet-gallery/exhibits/pkgnet-vignette/pkgnet-vignette.html) on the pkgnet gallery. ([#200](https://github.com/uptake/pkgnet/pull/200))
    * A new vignette ["Publishing Your pkgnet Package Report"](https://uptake.github.io/pkgnet/articles/publishing-reports.html) has been added that discusses `CreatePackageVignette` and the new gallery.  
* Roxygen documentation has been improved. Each reporter's documentation is now more complete. Additionally, there is a new package documentation article that introduces pkgnet, accessible with `?pkgnet`. ([#192](https://github.com/uptake/pkgnet/pull/192), [#193](https://github.com/uptake/pkgnet/pull/193), [#198](https://github.com/uptake/pkgnet/pull/198))

## CHANGES

* Standardizing on the language "dependency" and "reverse dependency" to describe the directed graph relationships in the package. This completes the change introduced in v0.3.0 where edge direction convention was set to point in the direction of dependency. So this means that "depend on" follows the edge arrow direction, and "reverse depends on" is reverse edge arrow direction. ([#191](https://github.com/uptake/pkgnet/issues/106), [#181](https://github.com/uptake/pkgnet/pull/181))
* `outSubgraphSize` and `inSubgraphSize` have been replaced with `numRecursiveDeps` and `numRecursiveRevDeps`, which are the former minus one (by not counting the node itself). ([#191](https://github.com/uptake/pkgnet/issues/106), [#181](https://github.com/uptake/pkgnet/pull/181))
* Per the new `DirectedGraph` feature, reporters' `pkg_graph` field now contain an object of new `DirectedGraph` class. Previously it held an igraph object. This igraph object is now instead available at `pkg_graph$igraph`. See NEW FEATURES section for other details about the new `pkg_graph` object. ([#181](https://github.com/uptake/pkgnet/pull/181))
* Default measures now exist for each reporter. These can be calculated with the
new method `calculate_default_measures` on reporters. ([#181](https://github.com/uptake/pkgnet/pull/181))
    * The report from `CreatePackageReport` will now only show default measures.
* Reporters now only allow packages to be set once. To report on a new package, please instantiate a new instance of the reporter of interest. ([#106](https://github.com/uptake/pkgnet/issues/106), [#181](https://github.com/uptake/pkgnet/pull/181))
* The report from `CreatePackageReport` now prints the version of pkgnet used at the bottom. ([#181](https://github.com/uptake/pkgnet/pull/181))
* `AbstractPackageReporter` and `AbstractGraphReporter` are no longer exported. These are base classes that are not meant to be used directly. ([#190](https://github.com/uptake/pkgnet/issues/190), [#198](https://github.com/uptake/pkgnet/pull/198))
* Wide in package reports are now horizontally scrollable instead of making the page wider. ([#200](https://github.com/uptake/pkgnet/pull/200))

## BUG FIXES
* Static outputs shown in the vignette that were outdated have been updated. ([#189](https://github.com/uptake/pkgnet/issues/189), [#181](https://github.com/uptake/pkgnet/pull/181))

# pkgnet 0.3.2

## NEW FEATURES
None

## CHANGES
* Added unit tests for network measure calculations ([#166](https://github.com/uptake/pkgnet/pull/166)).
* Revised unit test setup and teardown files to enable devtools::test() to work as well as CRAN server testing ([#167](https://github.com/uptake/pkgnet/pull/167))

## BUG FIXES
* Corrected node statistics table merging error ([#165](https://github.com/uptake/pkgnet/issues/165), [#166](https://github.com/uptake/pkgnet/pull/166))
* Added a NAMESPACE entry for knitr to suppress warning on CRAN server checks ([#168](https://github.com/uptake/pkgnet/pull/168))

# pkgnet 0.3.1

## NEW FEATURES
None

## CHANGES
* Unit testing strategy on CRAN vs Travis and local. See [#160](https://github.com/uptake/pkgnet/issues/160) for details. 

## BUG FIXES
None

# pkgnet 0.3.0

## NEW FEATURES
* `InheritanceReporter`, a reporter for R6, Reference, and S4 class inheritance relationships within a package. ([#14](https://github.com/uptake/pkgnet/issues/14), [#129](https://github.com/uptake/pkgnet/pull/129))
* Dropdown menu in graph visualizations for selecting which node to highlight. ([#132](https://github.com/uptake/pkgnet/issues/132), [#143](https://github.com/uptake/pkgnet/pull/143))

## CHANGES
* Edge direction reversed to align with [UML dependency diagram](https://en.wikipedia.org/wiki/Dependency_(UML)) convention. Now, if A depends on B, then A->B. ([#131](https://github.com/uptake/pkgnet/issues/131), [#143](https://github.com/uptake/pkgnet/pull/143))
* Reporters now support all layouts available in igraph. Use `grep("^layout_\\S", getNamespaceExports("igraph"), value = TRUE)` to see valid options. ([#143](https://github.com/uptake/pkgnet/pull/143))
* `FunctionReporter` now utilizes graphopt layout by default. ([#143](https://github.com/uptake/pkgnet/pull/143))
* `FunctionReporter` now supports non-exported functions and R6 class methods. ([#123](https://github.com/uptake/pkgnet/issues/123), [#128](https://github.com/uptake/pkgnet/pull/128))
* Orphaned node clustering was removed in favor of using layout to better handle graphs with many orphaned nodes. ([#102](https://github.com/uptake/pkgnet/issues/102), [#143](https://github.com/uptake/pkgnet/pull/143))
* Testing strategy with subpackages are now CRAN and TRAVIS compatible. ([#121](https://github.com/uptake/pkgnet/issues/121), [#139](https://github.com/uptake/pkgnet/pull/139), [#144](https://github.com/uptake/pkgnet/pull/144))
* Test package `milne` created for unit testing of `InheritanceReporter` and R6 method support in `FunctionReporter`. ([#128](https://github.com/uptake/pkgnet/issues/128), [#129](https://github.com/uptake/pkgnet/pull/129))
* Width of html reports now adjust to size of screen. ([#143](https://github.com/uptake/pkgnet/pull/143))
* Default node colors are now colorblind accessible. ([#130](https://github.com/uptake/pkgnet/issues/130), [#141](https://github.com/uptake/pkgnet/pull/141))
* Additional various improvements to UX for package reports. ([#143](https://github.com/uptake/pkgnet/pull/143))

## BUG FIXES
* Rendering of the table in Function Network tab. ([#136](https://github.com/uptake/pkgnet/issues/136), [#138](https://github.com/uptake/pkgnet/pull/138))
