##### TESTS #####

## PUBLIC INTERFACE ##

test_that('FunctionReporter public interface is as expected', {

    publicInterfaceExpected <- c(
        # R6 Special Methods
        ".__enclos_env__"
        , "clone"

        # Graph Reporter fields and active bindings
        , "pkg_name"
        , "nodes"
        , "edges"
        , "pkg_graph"
        , "network_measures"
        , "graph_viz"
        , "layout_type"

        # Graph Reporter methods
        , "set_package"
        , "calculate_default_measures"
        , "get_summary_view"
        , "report_markdown_path"

        # FunctionReporter-specific
        # none
    )

    reporter <- pkgnet::FunctionReporter$new()
    expect_setequal(object = names(reporter)
                    , expected = publicInterfaceExpected)
})


### USAGE OF PUBLIC AND PRIVATE METHODS AND FIELDS

test_that('FunctionReporter works end-to-end for typical use', {

    testObj <- FunctionReporter$new()

    # inherited set_package works, with pkg_path
    expect_silent({
        testObj$set_package(
            pkg_name = "baseballstats"
            # Covr only works on source code. find.package path will not work
            # covr also requires an absolute path, which is provided by system.file
            , pkg_path = system.file("baseballstats"
                                     , package = "pkgnet"
                                     , lib.loc = Sys.getenv('PKGNET_TEST_LIB')
            )
        )
    })

    # pkg_name works
    expect_equal(object = testObj$pkg_name
                 , expected = "baseballstats"
                 , info = "$pkg_name did not return expected package name")

    ## Node and Edge extraction work ##
    expect_true(data.table::is.data.table(testObj$nodes))
    expect_true(object = is.element("node", names(testObj$nodes))
                , info = "Node column created")

    expect_true(data.table::is.data.table(testObj$edges))
    expect_true(object = all(c("TARGET", "SOURCE") %in% names(testObj$edges))
                , info = "TARGET and SOURCE fields in edge table at minimum")


    ## pkg_graph works ##
    expect_true({"AbstractGraph" %in% class(testObj$pkg_graph)})
    expect_true({"DirectedGraph" %in% class(testObj$pkg_graph)})
    expect_true({igraph::is_igraph(testObj$pkg_graph$igraph)})
    expect_setequal(
        object = igraph::vertex_attr(testObj$pkg_graph$igraph)[['name']]
        , expected = testObj$nodes[, node]
    )
    expect_setequal(
        object = igraph::as_edgelist(testObj$pkg_graph$igraph)[,1]
        , expected = testObj$edges[, SOURCE]
    )
    expect_setequal(
        object = igraph::as_edgelist(testObj$pkg_graph$igraph)[,2]
        , expected = testObj$edges[, TARGET]
    )

    ## calculate_default_measures works ##

    expect_true({
        testObj$calculate_default_measures()
        TRUE
    })
    # Default node measures were generated
    expect_true({
        all(testObj$pkg_graph$default_node_measures %in% names(testObj$nodes))
    })
    # Default graph measures were generated
    expect_true({
        all(testObj$pkg_graph$default_graph_measures %in% names(testObj$network_measures))
    })

    # Coverage measures were generated
    expect_true(object = all( c("coverageRatio"
                                , "meanCoveragePerLine"
                                , "totalLines"
                                , "coveredLines"
                                , "filename")
                              %in% names(testObj$nodes))
                , info = "Not all expected function coverage measures are in nodes table"
    )

    ## graph_viz works ##
    expect_true(object = is.element("visNetwork", attributes(testObj$graph_viz)))
    expect_equivalent(
        object = as.data.table(testObj$graph_viz$x$nodes)[, .(id)]
        , expected = testObj$nodes[, .(id = node)]
        , ignore.col.order = TRUE
        , ignore.row.order = TRUE
    )
    expect_equivalent(
        object = as.data.table(testObj$graph_viz$x$edges)[, .(from, to)]
        , expected = testObj$edges[, .(from = SOURCE, to = TARGET)]
        , ignore.col.order = TRUE
        , ignore.row.order = TRUE
    )
})

# covr builds an empty result's "functions" column as numeric(0),
# which used to break the node join (#368)
test_that('FunctionReporter skips coverage cleanly when covr returns no results', {

    testthat::local_mocked_bindings(
        package_coverage = function(...) {
            structure(
                list()
                , class = "coverage"
                , package = list(package = "baseballstats")
            )
        }
        , .package = "covr"
    )

    testObj <- FunctionReporter$new()
    testObj$set_package(
        pkg_name = "baseballstats"
        , pkg_path = system.file(
            "baseballstats"
            , package = "pkgnet"
            , lib.loc = Sys.getenv('PKGNET_TEST_LIB')
        )
    )

    expect_warning(
        testObj$calculate_default_measures()
        , regexp = "covr returned no coverage results for baseballstats"
    )
    expect_false("coverageRatio" %in% names(testObj$nodes))
    expect_null(testObj$network_measures[['packageTestCoverage.mean']])
    expect_true(
        all(testObj$pkg_graph$default_node_measures %in% names(testObj$nodes))
    )
})

test_that('update_nodes joins when the node column of new columns is not character', {

    testObj <- FunctionReporter$new()
    testObj$set_package(pkg_name = "baseballstats")
    nodeNames <- testObj$nodes[, node]

    newColsDT <- data.table::data.table(
        node = factor(nodeNames[1])
        , newCol = 1
    )
    testObj$.__enclos_env__$private$update_nodes(newColsDT)
    expect_identical(
        object = testObj$nodes[node == nodeNames[1], newCol]
        , expected = 1
    )
    expect_true(all(is.na(testObj$nodes[node != nodeNames[1], newCol])))

    emptyDT <- data.table::data.table(node = numeric(0), emptyCol = numeric(0))
    expect_silent(testObj$.__enclos_env__$private$update_nodes(emptyDT))
    expect_true(all(is.na(testObj$nodes[, emptyCol])))
})

test_that('FunctionReporter can directly generate pkg_graph', {
    testObj <- FunctionReporter$new()$set_package("baseballstats")
    expect_true("AbstractGraph" %in% class(testObj$pkg_graph))
    expect_true(object = igraph::is_igraph(testObj$pkg_graph$igraph)
                , info = "Package graph did not successfuly generate igraph object")
})

test_that('FunctionReporter can directly generate graph_viz', {
    testObj <- FunctionReporter$new()$set_package("baseballstats")
    expect_true(object = is.element("visNetwork", attributes(testObj$graph_viz)))
})

test_that("FunctionReporter does not let you set_package twice", {
    expect_error({
        x <- FunctionReporter$new()
        x$set_package("baseballstats")
        x$set_package("baseballstats")
    }, regexp = "A package has already been set for this reporter")
})

test_that("FunctionReporter rejects bad packages with an informative error", {
    expect_error({
        testObj <- FunctionReporter$new()
        testObj$set_package(
            pkg_name = "w0uldNEverB33aPackageName"
        )
    }, regexp = "pkgnet could not find an installed package named 'w0uldNEverB33aPackageName'. Please install the package first.")
})

test_that("FunctionReporter rejects bad pkg_path with an informative error", {
    expect_error({
        x <- FunctionReporter$new()
        x$set_package(pkg_name = "baseballstats", pkg_path = "hopefully/not/a/real/path")
    }, regexp = "Package directory does not exist: hopefully/not/a/real/path")
})

test_that("set_package works with relative pkg_path",{
    # set_package works
    expect_silent({
        testObj <- FunctionReporter$new()

        # testing set_package with a pkg_path that is relative to the current directory
        entry_wd <- getwd()
        baseball_dir <- system.file(
            'baseballstats'
            , package='pkgnet'
            , lib.loc = Sys.getenv('PKGNET_TEST_LIB')
        )
        parent_dir <- dirname(baseball_dir)
        setwd(parent_dir)

        testObj$set_package(
            pkg_name = "baseballstats"
            , pkg_path = 'baseballstats'
        )
        setwd(entry_wd)
    })

    # Sometimes with R CMD CHECK the temp dir begins /private/vars. Other times, just /vars.
    # Also, sometimes there are double slashes.
    fmtPath <- function(path){
        out <- gsub('^/private', '', path)
        out <- gsub('//', '/', out)
        out <- tools::file_path_as_absolute(out)
        return(out)
    }

    # Correct path
    expect_identical(
        object = fmtPath(testObj$.__enclos_env__$private$pkg_path)
        , expected = fmtPath(baseball_dir)
        , info = "set_package did not use the absolute path of the directory"
    )
})

test_that('FunctionReporter$report_markdown_path returns path to real file', {
    reporter <- FunctionReporter$new()
    expect_true(is.character(reporter$report_markdown_path))
    expect_true(file.exists(reporter$report_markdown_path))
})


### NETWORK EXTRACTION HELPER FUNCTIONS ###

test_that(".parse_function correctly parses expressions for symbols", {
    # Correctly parses body of function and finds all function symbols
    expect_true({
        myfunc <- function() {
            x <- innerfunc1()
            y <- innerfunc2()
            z <- innerfunc3(innerfunc4())
            2+2
        }
        result <- pkgnet:::.parse_function(body(myfunc))
        all(c("innerfunc1", "innerfunc2", "innerfunc3", "innerfunc4") %in% result)
    })
})

test_that(".parse_function correctly ignores right side of list extraction", {
    # Correctly keeps left side of $ but drops right side of $
    expect_true({
        result <- pkgnet:::.parse_function(quote(myfunc()$listitem))
        "myfunc" %in% result & !("listitem" %in% result)
    })
})

test_that(".parse_function correctly handles break control statement", {
    # Correctly parses body of function and finds all function symbols
    expect_true({
        myfunc <- function() {
            x <- innerfunc1()
            y <- innerfunc2()
            z <- innerfunc3(innerfunc4())
            for (i in 1:10){
                if(i==5){
                    break
                }
            }
        }
        result <- pkgnet:::.parse_function(body(myfunc))
        all(c("innerfunc1", "innerfunc2", "innerfunc3", "innerfunc4") %in% result)
    })
})

test_that(".parse_function correctly handles next control statement", {
    # Correctly parses body of function and finds all function symbols
    expect_true({
        myfunc <- function() {
            x <- innerfunc1()
            y <- innerfunc2()
            z <- innerfunc3(innerfunc4())
            for (i in 1:10){
                if(i==5){
                    next
                }
            }
        }
        result <- pkgnet:::.parse_function(body(myfunc))
        all(c("innerfunc1", "innerfunc2", "innerfunc3", "innerfunc4") %in% result)
    })
})

test_that(".parse_function resolves do.call function names given as strings", {
    myfunc <- function() {
        do.call("innerfunc1", list(innerfunc2()))
    }
    result <- pkgnet:::.parse_function(body(myfunc))
    expect_true(all(c("innerfunc1", "innerfunc2") %in% result))
})

test_that(".parse_function handles do.call with a non-syntactic function name", {
    myfunc <- function() {
        do.call("[<-", list(x, 1, value = innerfunc1()))
    }
    result <- pkgnet:::.parse_function(body(myfunc))
    expect_true("innerfunc1" %in% result)
})

test_that(".parse_closure finds calls made in default argument values", {
    myfunc <- function(a, b = 1, c = defaultfunc(a), d = NULL) {
        bodyfunc()
    }
    result <- pkgnet:::.parse_closure(myfunc)
    expect_true(all(c("defaultfunc", "bodyfunc") %in% result))
})

test_that(".called_by creates edges for calls made in default argument values", {
    pkg_env <- new.env()
    pkg_env$helper <- function(x) x
    pkg_env$other <- function() NULL
    pkg_env$caller <- function(obj, res = helper(obj)) {
        other()
    }
    edgeDT <- pkgnet:::.called_by(
        fname = "caller"
        , all_functions = c("helper", "other", "caller")
        , pkg_env = pkg_env
    )
    expect_setequal(edgeDT[["TARGET"]], c("helper", "other"))
    expect_true(all(edgeDT[["SOURCE"]] == "caller"))
})

test_that(".parse_R6_expression finds calls made in default argument values", {
    myr6method <- function(x = regularfunc1(), y = self$public_method()) {
        NULL
    }
    result <- pkgnet:::.parse_R6_expression(formals(myr6method))
    expect_true(all(c("regularfunc1", "self$public_method") %in% result))
})

test_that(".parse_R6_expression correctly parses expressions for symbols", {
    # Correctly parses body of function and finds all function symbols
    expect_true({
        myr6method <- function() {
            x <- regularfunc1()
            z <- regularfunc2(regularfunc3())
            self$public_method()
            self$active_binding <- "new_value"
            private$private_method
            2+2
        }
        result <- pkgnet:::.parse_R6_expression(body(myr6method))
        all(c("regularfunc1", "regularfunc2", "regularfunc3", "self$public_method"
              , "self$active_binding", "private$private_method"
        ) %in% result)
    })
})

test_that(".parse_R6_expression correctly ignores right side of list extraction", {
    # Correctly keeps left side of $ but drops right side of $ for non-keywords
    expect_true({
        result <- pkgnet:::.parse_function(quote(myfunc()$listitem))
        "myfunc" %in% result & !("listitem" %in% result)
    })
})

test_that(".parse_R6_expression correctly parses expressions containing a break statement", {
    # Correctly parses body of function and finds all function symbols
    expect_true({
        myr6method <- function() {
            x <- regularfunc1()
            z <- regularfunc2(regularfunc3())
            self$public_method()
            self$active_binding <- "new_value"
            private$private_method
            for (i in 1:10){
                if(i==5){
                    break
                }
            }
            2+2
        }
        result <- pkgnet:::.parse_R6_expression(body(myr6method))
        all(c("regularfunc1", "regularfunc2", "regularfunc3", "self$public_method"
              , "self$active_binding", "private$private_method"
        ) %in% result)
    })
})

test_that(".parse_R6_expression correctly parses expressions containing a next statements", {
    # Correctly parses body of function and finds all function symbols
    expect_true({
        myr6method <- function() {
            x <- regularfunc1()
            z <- regularfunc2(regularfunc3())
            self$public_method()
            self$active_binding <- "new_value"
            private$private_method
            for (i in 1:10){
                if(i==5){
                    next
                }
            }
            2+2
        }
        result <- pkgnet:::.parse_R6_expression(body(myr6method))
        all(c("regularfunc1", "regularfunc2", "regularfunc3", "self$public_method"
              , "self$active_binding", "private$private_method"
        ) %in% result)
    })
})

test_that(".is_listable_expr treats external pointers as unlistable", {
    ptr <- new("externalptr")
    expect_false(pkgnet:::.is_listable_expr(ptr))
})

test_that(".parse_function falls back when as.list fails on listable objects", {
    if (!methods::isClass("PkgnetNoListable")) {
        methods::setClass("PkgnetNoListable", slots = c(x = "numeric"))
    }
    obj <- methods::new("PkgnetNoListable", x = 1)

    expect_true(pkgnet:::.is_listable_expr(obj))
    expect_error(as.list(obj))

    result <- expect_warning(
        pkgnet:::.parse_function(obj),
        regexp = "Expression parsing: as\\.list\\(\\) failed"
    )
    expect_true(is.character(result))
    expect_length(result, 1)
})

test_that(".parse_R6_expression falls back when as.list fails on listable objects", {
    if (!methods::isClass("PkgnetNoListable")) {
        methods::setClass("PkgnetNoListable", slots = c(x = "numeric"))
    }
    obj <- methods::new("PkgnetNoListable", x = 1)

    expect_true(pkgnet:::.is_listable_expr(obj))
    expect_error(as.list(obj))

    result <- expect_warning(
        pkgnet:::.parse_R6_expression(obj),
        regexp = "Expression parsing: as\\.list\\(\\) failed"
    )
    expect_true(is.character(result))
    expect_length(result, 1)
})


test_that("FunctionReporter R6 edge extraction handles case where all methods have the same number of dependencies", {

    testObj <- FunctionReporter$new()$set_package('silverstein')

    expect_equal(testObj$edges,
                 data.table::data.table(SOURCE = c("Carrots$private_methods$finalize",
                                                   "Carrots$public_methods$initialize"),
                                        TARGET = c("couplet_2",
                                                   "couplet_1"),key = c("SOURCE","TARGET")))
})


test_that("FunctionReporter determines exports from the namespace, not the attached environment", {

    testthat::skip_if_not_installed("pkgload")

    # Start from a clean slate so load_all() does not have to patch an
    # already-loaded namespace
    if (isNamespaceLoaded("silverstein")) {
        unloadNamespace("silverstein")
    }

    # devtools::load_all() copies the whole namespace into package:<pkg>, so
    # listing that environment makes every function look exported (#347)
    pkgload::load_all(
        path = system.file("silverstein", package = "pkgnet")
        , quiet = TRUE
    )
    on.exit(pkgload::unload("silverstein"), add = TRUE)

    # couplet_1 is not in silverstein's NAMESPACE, but load_all() attaches it
    expect_true("couplet_1" %in% ls("package:silverstein"))

    testObj <- FunctionReporter$new()$set_package('silverstein')

    expect_false(testObj$nodes[node == "couplet_1", isExported])
    expect_false(testObj$nodes[node == "couplet_2", isExported])
    expect_true(testObj$nodes[node == "Carrots$public_methods$initialize", isExported])
})
