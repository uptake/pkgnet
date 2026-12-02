#' Abstract Network Reporter Class
#'
#' @description
#' \pkg{pkgnet} defines several package reporter R6 classes that model
#' a particular network aspect of a package as a graph. These network
#' reporter classes are extended from \code{AbstractGraphReporter}, which
#' itself extends the \code{\link[=AbstractPackageReporter]{AbstractPackageReporter}}
#' with graph-modeling-related functionality. 
#'
#' This article describes the additional fields added by the \code{AbstractGraphReporter} class definition.
#' @keywords internal
#' @concept Reporters
#' @importFrom R6 R6Class
#' @importFrom DT datatable formatRound
#' @importFrom data.table data.table copy setkeyv
#' @importFrom assertthat assert_that
#' @importFrom grDevices colorRamp colorRampPalette rgb
#' @importFrom htmlwidgets onRender
#' @importFrom magrittr %>%
#' @importFrom visNetwork visNetwork visIgraphLayout visEdges visOptions
# visGroups visLegend
AbstractGraphReporter <- R6::R6Class(
    "AbstractGraphReporter"
    , inherit = AbstractPackageReporter

    , public = list(
        #' @description
        #' Calculates the default node and network measures for this reporter.
        #' @return Self, invisibly.
        calculate_default_measures = function() {
            self$pkg_graph$node_measures(
                measures = self$pkg_graph$default_node_measures
            )
            self$pkg_graph$graph_measures(
                measures = self$pkg_graph$default_graph_measures
            )
            return(invisible(self))
        }

        #' @description 
        #' Creates a summary table formatted for display.
        #' @return A \code{DT} object
        , get_summary_view = function(){

            # Create DT for display of the nodes data.table
            tableObj <- DT::datatable(
                data = self$nodes[order(node)]
                , rownames = FALSE
                , options = list(
                    searching = FALSE
                    , pageLength = 50
                    , lengthChange = FALSE
                    , scrollX = TRUE
                )
            )

            # Round the double columns to three digits for formatting reasons
            doubleCols <- names(which(unlist(lapply(tableObj$x$data, is.double))))

            tableObj <- DT::formatRound(
                columns = doubleCols
                , table = tableObj
                , digits = 3
            )
            return(tableObj)
        }

    ) # /public

    , active = list(
        #' @field nodes A data.table, containing information about
        #' the nodes of the network the reporter is analyzing. The \code{node} 
        #' column acts the identifier. Read-only.
        nodes = function(){
            if (is.null(private$cache$nodes)){
                invisible(private$extract_nodes())
            }
            invisible(private$cache$nodes)
        },

        #' @field edges A data.table, containing information about
        #' the edge connections of the network the reporter is analyzing. Each
        #' row is one edge, and the columns \code{SOURCE} and \code{TARGET}
        #' specify the node identifiers. Read-only.
        edges = function(){
            if (is.null(private$cache$edges)) {
                invisible(private$extract_edges())
            }
            invisible(private$cache$edges)
        },

        #' @field network_measures A list, containing any measures 
        #' of the network calculated by the reporter. Read-only.
        network_measures = function() {
            return(c(private$cache$network_measures
                     , private$cache$pkg_graph$graph_measures()))
        },

        #' @field pkg_graph a graph model object. See \link{DirectedGraph}
        #' for additional documentation. Read-only.
        pkg_graph = function(){
            if (is.null(private$cache$pkg_graph)){
                if (is.null(private$graph_class)) {
                    log_fatal("Reporter must set valid graph class.")
                }

                # Get graph object constructor
                assertthat::assert_that(
                    private$graph_class %in% names(getNamespace('pkgnet'))
                )
                graphConstructor <- get(private$graph_class
                                        , pos = getNamespace('pkgnet')
                                        )

                log_info("Creating graph model for network...")
                pkg_graph <- graphConstructor$new(self$nodes, self$edges)
                private$cache$pkg_graph <- pkg_graph
                log_info("...graph model stored as pkg_graph.")
            }
            return(private$cache$pkg_graph)
        },

        #' @field graph_viz a graph visualization object. A 
        #' \code{\link[visNetwork:visNetwork]{visNetwork::visNetwork}} object.
        #' Read-only.
        graph_viz = function(){
            if (is.null(private$cache$graph_viz)) {
                private$cache$graph_viz <- private$plot_network()
            }
            return(private$cache$graph_viz)
        },

        #' @field layout_type a character string, the current layout type for the graph visualization. 
        #' Can be assigned a new valid layout type value. Use use \code{grep("^layout_\\\\S", getNamespaceExports("igraph"), value = TRUE)} to see valid options.
        layout_type = function(layout) {
            # If user using <- assignment, set layout and reset viz
            if (!missing(layout)) {
                # Input validation
                assertthat::assert_that(
                    layout %in% .igraphAvailableLayouts()
                    , msg = sprintf(
                        "%s is not a supported layout by igraph. See documentation."
                        , layout
                    )
                )
                # Reset graph viz if it already exists
                if (!is.null(private$cache$graph_viz)) {
                    private$reset_graph_viz()
                }

                private$private_layout_type <- layout
            }
            # Otherwise, return the cached value
            return(private$private_layout_type)
        }
    ) # /active

    , private = list(
        plotNodeColorScheme = list(
            field = NULL
            , palette = '#97C2FC'
        ),

        # Default graph viz layout
        private_layout_type = "layout_nicely",

        # Class of graph to initialize
        # Should be constructor
        graph_class = NULL,

        # Protected private variables
        cache = list(
            nodes = NULL,
            edges = NULL,
            pkg_graph = NULL,
            network_measures = list(),
            graph_viz = NULL
        ),

        # Placeholder methods to extract ndoes and edges
        extract_nodes = function() {
            log_fatal('Node extraction not implemented for this reporter.')
        },
        extract_edges = function() {
            log_fatal('Edge extraction not implemented for this reporter.')
        },

        # Variables for the plot
        set_plot_node_color_scheme = function(field
                                              , palette){

            # Check field is length 1 string vector
            if (typeof(field) != "character" || length(field) != 1) {
                log_fatal(paste0("'field' in set_plot_node_color_scheme must be a string vector of length one. "
                                 , "Coloring by multiple fields not supported."))
            }

            # Confirm All Colors in palette are Colors
            areColors <- function(x) {
                sapply(x, function(X) {
                    tryCatch({
                        is.matrix(col2rgb(X))
                    }, error = function(e){
                        FALSE
                    })
                })
            }

            colorChecks <- areColors(palette)
            if (!all(colorChecks)) {
                notColors <- names(colorChecks)[colorChecks == FALSE]
                notColorsTXT <- paste(notColors, collapse = ", ")
                log_fatal(sprintf(
                    "The following are invalid colors: %s"
                    , notColorsTXT
                ))
            }

            private$plotNodeColorScheme <- list(
                field = field
                , palette = palette
            )

            log_info(sprintf("Node color scheme updated: field [%s], palette [%s]."
                             , private$plotNodeColorScheme[['field']]
                             , paste(private$plotNodeColorScheme[['palette']], collapse = ",")
            ))

            return(invisible(NULL))
        },

        # Function to update nodes data.table in-place
        update_nodes = function(newColsDT) {
            log_info('Updating cached nodes data.table with metadata...')

            # Validate that input has node column
            assertthat::assert_that(
                "node" %in% names(newColsDT)
                , anyDuplicated(newColsDT, by = 'node') == 0
            )

            # Joins against character node names fail if the key column is another type
            newColsDT[, node := as.character(node)]
            data.table::setkeyv(newColsDT, 'node')

            # Iterate through each column and assign to nodes data.table inplace
            colsToAdd <- setdiff(names(newColsDT), "node")
            for (colName in colsToAdd) {
                self$nodes[, eval(colName) := newColsDT[node, get(colName)]]
            }

            return(invisible(NULL))
        },

        # Creates visNetwork graph viz object
        # Uses pkg_graph active binding
        plot_network = function(){

            log_info("Plotting graph visualization...")

            log_info(paste("Using igraph layout:", self$layout_type))

            ## FORMAT NODES ##

            # format for plot
            plotDTnodes <- data.table::copy(self$nodes) # Don't modify original
            plotDTnodes[, id := node]
            plotDTnodes[, label := id]

            ## Color Nodes

            # Flag for us to do stuff later
            colorByGroup <- FALSE

            # If no field specified, use uniform color for all nodes
            if (is.null(private$plotNodeColorScheme[['field']])) {

                # Default Color for all Nodes
                plotDTnodes[, color := private$plotNodeColorScheme[['palette']]]

            # Otherwise use specified field to color node
            } else {

                # Fetch Color Scheme Values
                colorFieldName <- private$plotNodeColorScheme[['field']]

                # Check that that column exists in nodes table
                if (!is.element(colorFieldName, names(self$nodes))) {
                    log_fatal(sprintf(paste0("'%s' is not a field in the nodes table",
                                             " and as such cannot be used in plot color scheme.")
                                      , private$plotNodeColorScheme[['field']])
                    )
                }

                colorFieldPalette <- private$plotNodeColorScheme[['palette']]
                colorFieldValues <- plotDTnodes[, unique(get(colorFieldName))]
                log_info(sprintf("Coloring plot nodes by %s...", colorFieldName))

                # If colorFieldValues are character or factor
                # then we are coloring by group
                if (is.character(colorFieldValues) | is.factor(colorFieldValues)) {

                    # Create palette by unique values
                    valCount <- length(colorFieldValues)
                    newPalette <- grDevices::colorRampPalette(colors = colorFieldPalette)(valCount)

                    # For each character value, update all nodes with that value
                    plotDTnodes[, color := newPalette[.GRP], by = .(get(colorFieldName))]

                    # Set the group column to the field
                    plotDTnodes[, group := get(colorFieldName)]

                    # Set flag for us to build a legend in the graph viz later
                    colorByGroup <- TRUE

                # If colorFieldValues are numeric, assume continuous variable
                # Then we want to create a continuous palette
                } else if (is.numeric(colorFieldValues)) {


                    # Create Continuous Color Palette
                    newPalette <- grDevices::colorRamp(colors = colorFieldPalette)

                    # Scale Values to be with range 0 - 1
                    plotDTnodes[!is.na(get(colorFieldName)), scaledColorValues := get(colorFieldName) / max(get(colorFieldName))]

                    # Assign Color Values From Palette
                    plotDTnodes[!is.na(scaledColorValues), color := grDevices::rgb(newPalette(scaledColorValues), maxColorValue = 255)]

                    # NA Values get gray color
                    plotDTnodes[is.na(scaledColorValues), color := "gray"]

                # If none of the above, something is wrong
                } else {
                    # Error Out
                    log_fatal(
                        sprintf(
                            paste0("A character, factor, or numeric field can be used to color nodes. "
                                , "Field %s is of type %s.")
                            , colorFieldName
                            , typeof(colorFieldValues)
                        )
                    )
                } # end non-default color field
            } # end color setting

            # Order nodes alphabetically to make them easier to find in dropdown
            data.table::setkeyv(plotDTnodes, 'id')

            ## END FORMAT NODES##

            ## FORMAT EDGES ##

            if (length(self$edges) > 0) {
                plotDTedges <- data.table::copy(self$edges) # Don't modify original
                plotDTedges[, from := SOURCE]
                plotDTedges[, to := TARGET]
                plotDTedges[, color := '#848484']
            } else {
                plotDTedges <- NULL
            }

            ## END FORMAT EDGES ##

            # Create Plot
            g <- (visNetwork::visNetwork(nodes = plotDTnodes
                                        , edges = plotDTedges)
                %>% visNetwork::visIgraphLayout(layout = self$layout_type)
                %>% visNetwork::visEdges(arrows = 'to')

                # Default options
                %>% visNetwork::visOptions(
                        highlightNearest = list(
                            enabled = TRUE
                            , degree = nrow(plotDTnodes) # guarantee full path
                            , algorithm = "hierarchical"
                        )
                    , nodesIdSelection = TRUE
                )
            )

            g <- private$add_node_size_selector(
                g = g
                , plotDTnodes = plotDTnodes
            )


            if (colorByGroup) {
                # Add group definitions
                for (groupVal in colorFieldValues) {
                    thisGroupColor <- plotDTnodes[
                            get(colorFieldName) == groupVal
                            , color
                        ][1]
                    g <- visNetwork::visGroups(
                        graph = g
                        , groupname = groupVal
                        , color = thisGroupColor
                    )
                }

                # Add legend
                if (length(colorFieldValues) > 1) {
                    g <- visNetwork::visLegend(
                        graph = g
                        , position = "right"
                        , main = list(
                            text = colorFieldName
                            , style = 'font-family: "Helvetica Neue", Helvetica, Arial, sans-serif;'
                        )
                    )
                }
            }

            log_info("...done plotting visualization.")

            # Save plot in the cache
            private$cache$graph_viz <- g

            return(g)
        },

        # Adds a dropdown to the graph viz that resizes nodes by a numeric
        # column of the nodes table. Defaults to uniform node size.
        add_node_size_selector = function(g, plotDTnodes) {

            sizeFields <- Filter(
                f = function(colName) {is.numeric(self$nodes[[colName]])}
                , x = names(self$nodes)
            )

            if (length(sizeFields) == 0) {
                return(g)
            }

            nodeSizes <- lapply(
                X = sizeFields
                , FUN = function(colName) {.scaleNodeSizes(plotDTnodes[[colName]])}
            )
            names(nodeSizes) <- sizeFields

            g <- htmlwidgets::onRender(
                x = g
                , jsCode = .nodeSizeSelectorJS
                , data = list(
                    ids = plotDTnodes[['id']]
                    , sizes = nodeSizes
                )
            )

            return(g)
        },

        # Function to reset cached graph_viz
        reset_graph_viz = function() {
            log_info('Resetting cached graph_viz...')
            private$cache$graph_viz <- NULL
            return(invisible(NULL))
        }

    ) # /private
)

# [title] Available Graph Layout Functions from igraph
# [name] .igraphAvailableLayouts
# [description] Returns available \link[igraph:layout_]{igraph layout function}
# names. These names can be passed to
# \code{\link[visNetwork:visIgraphLayout]{visNetwork::visIgraphLayout}} or set
# as the \code{layout_type} for any reporters that inherit from
# \code{\link{AbstractGraphReporter}}.
# [return] a character vector of igraph layout function names
.igraphAvailableLayouts <- function() {
    return(grep("^layout_\\S", getNamespaceExports("igraph"), value = TRUE))
}

# [title] Scale Values to Node Sizes
# [name] .scaleNodeSizes
# [description] Maps numeric values onto node radii so that node area is
# proportional to the value's position within the observed range. Missing
# and non-finite values, or a column with no spread, return NA, which
# leaves those nodes at the default size.
# [param] values a numeric vector
# [param] minSize radius for the smallest value
# [param] maxSize radius for the largest value
# [return] a numeric vector of node sizes, the same length as values
.scaleNodeSizes <- function(values, minSize = 10, maxSize = 50) {
    values <- as.numeric(values)
    sizes <- rep(NA_real_, length(values))
    isFinite <- is.finite(values)

    if (!any(isFinite)) {
        return(sizes)
    }

    valRange <- range(values[isFinite])
    if (valRange[1] == valRange[2]) {
        return(sizes)
    }

    scaled <- (values[isFinite] - valRange[1]) / (valRange[2] - valRange[1])
    sizes[isFinite] <- sqrt(minSize^2 + scaled * (maxSize^2 - minSize^2))
    return(sizes)
}

# JavaScript passed to htmlwidgets::onRender() for the node size dropdown.
# "this" is the visNetwork widget instance, and data holds node ids plus
# one array of precomputed sizes per metric. Null sizes fall back to the
# size each node had when the graph was first drawn.
.nodeSizeSelectorJS <- "
function(el, x, data) {
    var network = this.network;
    if (!network || !data || !data.sizes) {
        return;
    }

    var nodesDS = network.body.data.nodes;
    var ids = [].concat(data.ids);
    var defaultSizes = {};
    ids.forEach(function(id) {
        var node = network.body.nodes[id];
        defaultSizes[id] = node ? node.options.size : undefined;
    });

    var select = document.createElement('select');
    select.className = 'dropdown';
    select.id = 'nodeSizeSelect' + el.id;
    select.title = 'Size nodes by a metric from the table';
    select.setAttribute('style', 'width: 200px; height: 26px; margin-left: 5px;');

    var noneOption = document.createElement('option');
    noneOption.value = '';
    noneOption.text = 'Size by: none';
    select.appendChild(noneOption);

    Object.keys(data.sizes).forEach(function(metric) {
        var option = document.createElement('option');
        option.value = metric;
        option.text = 'Size by: ' + metric;
        select.appendChild(option);
    });

    select.onchange = function() {
        var metric = select.value;
        var metricSizes = metric === '' ? null : [].concat(data.sizes[metric]);
        nodesDS.update(ids.map(function(id, i) {
            var size = metricSizes ? metricSizes[i] : null;
            return {
                id: id
                , size: (size === null || size === undefined) ? defaultSizes[id] : size
            };
        }));
    };

    var idList = document.getElementById('nodeSelect' + el.id);
    if (idList && idList.parentNode) {
        idList.parentNode.insertBefore(select, idList.nextSibling);
    } else {
        el.insertBefore(select, el.firstChild);
    }
}
"
