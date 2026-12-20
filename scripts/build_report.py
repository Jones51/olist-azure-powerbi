"""Generate the PBIR files of the report pages (stories R-02, R-03, R-04 and R-06).

Usage: python build_report.py <pages folder>
       e.g. python build_report.py powerbi/OlistAnalytics.Report/definition/pages
Rewrites pages.json and, for each page, page.json and visuals/<name>/visual.json.
Power BI Desktop must be closed. Design reference: docs/img/report-mockup-overview.png.
"""
import json
import sys
from pathlib import Path

VISUAL_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/visualContainer/2.7.0/schema.json"
PAGE_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/page/2.1.0/schema.json"
PAGES_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/pagesMetadata/1.1.0/schema.json"
# Page folder name, display name, navigation label and navigation button width.
PAGES = [
    ("pg01ExecutiveOverview", "Executive Overview", "Overview", 88),
    ("pg02Sales", "Sales", "Sales", 64),
    ("pg03DeliverySatisfaction", "Delivery & Satisfaction", "Delivery & Satisfaction", 168),
]
M = "Key Measures"
INK, MUTED, ACCENT, GRAY, PREVIOUS = "#0F172A", "#64748B", "#257DE0", "#CBD5E1", "#94A3B8"
# Text colors checked for WCAG AA contrast (4.5:1): white on NAV_ACTIVE, FOOTER on the page background.
NAV_ACTIVE, FOOTER = "#1B6AC9", "#475569"
TOOLTIP_PAGE = "pg90TooltipDetail"
WILDCARD = [{"dataViewWildcard": {"matchingOption": 1}}]


def lit(value):
    return {"expr": {"Literal": {"Value": value}}}


def text(value):
    return lit("'" + value.replace("'", "''") + "'")


def color(hex_value):
    return {"solid": {"color": lit(f"'{hex_value}'")}}


def measure_expr(name, table=M):
    return {"Measure": {"Expression": {"SourceRef": {"Entity": table}}, "Property": name}}


def measure_color(name):
    return {"solid": {"color": {"expr": measure_expr(name)}}}


def measure(name, display=None, table=M):
    p = {"field": measure_expr(name, table), "queryRef": f"{table}.{name}", "nativeQueryRef": name}
    if display:
        p["displayName"] = display
    return p


def column(table, name, display=None):
    p = {
        "field": {"Column": {"Expression": {"SourceRef": {"Entity": table}}, "Property": name}},
        "queryRef": f"{table}.{name}",
        "nativeQueryRef": name,
    }
    if display:
        p["displayName"] = display
    return p


def padding(top, bottom, left, right):
    return [{"properties": {"top": lit(f"{top}D"), "bottom": lit(f"{bottom}D"),
                            "left": lit(f"{left}D"), "right": lit(f"{right}D")}}]


def chrome(title=None, subtitle=None, flat=False, pad=(8, 8, 12, 12)):
    """Visual container objects: title, subtitle, background, border, padding."""
    vco = {"padding": padding(*pad)}
    vco["title"] = [{"properties": {"show": lit("true"), "text": text(title)}}] if title else \
        [{"properties": {"show": lit("false")}}]
    vco["subTitle"] = [{"properties": {"show": lit("true"), "text": text(subtitle)}}] if subtitle else \
        [{"properties": {"show": lit("false")}}]
    if flat:
        vco["background"] = [{"properties": {"show": lit("false")}}]
        vco["border"] = [{"properties": {"show": lit("false")}}]
    return vco


def container(name, x, y, w, h, z, tab, visual, filters=None):
    c = {
        "$schema": VISUAL_SCHEMA,
        "name": name,
        "position": {"x": x, "y": y, "z": z, "width": w, "height": h, "tabOrder": tab},
        "visual": visual,
    }
    if filters:
        c["filterConfig"] = {"filters": filters}
    return c


def sort_by(projection, direction):
    return {"sort": [{"field": projection["field"], "direction": direction}], "isDefaultSort": False}


def measure_filter(name, measure_name, kind, value):
    """Visual-level filter on a measure. kind: 1 = greater than, 4 = less than or equal."""
    return {
        "name": name,
        "field": measure_expr(measure_name),
        "type": "Advanced",
        "filter": {
            "Version": 2,
            "From": [{"Name": "m", "Entity": M, "Type": 0}],
            "Where": [{"Condition": {"Comparison": {
                "ComparisonKind": kind,
                "Left": {"Measure": {"Expression": {"SourceRef": {"Source": "m"}}, "Property": measure_name}},
                "Right": {"Literal": {"Value": value}},
            }}}],
        },
        "howCreated": "User",
    }


def textbox(name, x, y, w, h, z, value, size, hex_color, weight=None, align="left"):
    style = {"fontFamily": "Segoe UI", "fontSize": size, "color": hex_color}
    if weight:
        style["fontWeight"] = weight
    return container(name, x, y, w, h, z, 0, {
        "visualType": "textbox",
        "objects": {"general": [{"properties": {"paragraphs": [{
            "textRuns": [{"value": value, "textStyle": style}],
            "horizontalTextAlignment": align,
        }]}}]},
        "visualContainerObjects": chrome(flat=True, pad=(0, 0, 0, 0)),
    })


def text_card(name, x, y, w, h, z, tab, measure_name, size, font_color, flat=True, accent=False, pad=(0, 0, 0, 0)):
    """Card that shows a text measure (headline, insight, change label)."""
    objects = {
        "value": [{"properties": {"fontSize": lit(f"{size}D"), "fontColor": font_color},
                   "selector": {"id": "default"}}],
        "label": [{"properties": {"show": lit("false")}, "selector": {"id": "default"}}],
        "outline": [{"properties": {"show": lit("false")}, "selector": {"id": "default"}}],
    }
    if accent:
        objects["accentBar"] = [{"properties": {"show": lit("true"), "position": lit("'Left'"),
                                                "width": lit("4D"), "color": color(ACCENT)},
                                 "selector": {"id": "default"}}]
    return container(name, x, y, w, h, z, tab, {
        "visualType": "cardVisual",
        "query": {"queryState": {"Data": {"projections": [measure(measure_name)]}}},
        "objects": objects,
        "visualContainerObjects": chrome(flat=flat, pad=pad),
        "drillFilterOtherVisuals": True,
    })


def kpi(index, x, label, main, change=None, caption=None, spark_color=ACCENT, w=236):
    """One KPI tile: value card, a second line and a sparkline of the year.

    The second line is either change=(label measure, color measure) or a static caption.
    """
    n = 10 + index * 3
    y, h = 94, 146
    key = label.replace(" ", "")
    tile = container(f"v{n:02d}Kpi{key}", x, y, w, h, 1000 + index, 10 + index, {
        "visualType": "cardVisual",
        "query": {"queryState": {"Data": {"projections": [measure(main)]}}},
        "objects": {
            "value": [{"properties": {"fontSize": lit("20D")}, "selector": {"id": "default"}}],
            "label": [{"properties": {"show": lit("true"), "text": text(label), "fontSize": lit("9D")},
                       "selector": {"id": "default"}}],
            "outline": [{"properties": {"show": lit("false")}, "selector": {"id": "default"}}],
        },
        "visualContainerObjects": chrome(pad=(8, 84, 12, 12)),
        "drillFilterOtherVisuals": True,
    })
    if change:
        second = text_card(f"v{n + 1:02d}Change{key}", x + 4, y + 60, w - 8, 24, 1100 + index, 40 + index,
                           change[0], 9, measure_color(change[1]), pad=(0, 0, 8, 8))
    else:
        second = textbox(f"v{n + 1:02d}Caption{key}", x + 24, y + 62, w - 36, 20, 1100 + index, caption, "12px", MUTED)
    month = column("Date", "Month")
    spark = container(f"v{n + 2:02d}Spark{key}", x + 12, y + 86, w - 24, 54,
                      1200 + index, 60 + index, {
        "visualType": "lineChart",
        "query": {"queryState": {"Category": {"projections": [month]}, "Y": {"projections": [measure(main)]}},
                  "sortDefinition": sort_by(month, "Ascending")},
        "objects": {
            "categoryAxis": [{"properties": {"show": lit("false")}}],
            "valueAxis": [{"properties": {"show": lit("false"), "gridlineShow": lit("false")}}],
            "legend": [{"properties": {"show": lit("false")}}],
            "labels": [{"properties": {"show": lit("false")}}],
            "dataPoint": [{"properties": {"fill": color(spark_color)},
                           "selector": {"metadata": f"{M}.{main}"}}],
            "lineStyles": [{"properties": {"strokeWidth": lit("2D")}}],
        },
        "visualContainerObjects": chrome(flat=True, pad=(0, 0, 0, 0)),
        "drillFilterOtherVisuals": True,
    }, [measure_filter(f"FilterSparkMonths{index:07d}", "Revenue Complete Months", 1, "0D")])
    return [tile, second, spark]


def slicer(name, x, w, z, table, col, selected=None, header=None, sync=None, drill=True, search=False):
    """Dropdown slicer in the header band. sync = name of the group shared by all pages."""
    objects = {"data": [{"properties": {"mode": lit("'Dropdown'")}}],
               "header": [{"properties": {"show": lit("true"), "text": text(header or col)}}]}
    if selected is not None:
        objects["general"] = [{"properties": {"filter": {"filter": {
            "Version": 2,
            "From": [{"Name": "t", "Entity": table, "Type": 0}],
            "Where": [{"Condition": {"In": {
                "Expressions": [{"Column": {"Expression": {"SourceRef": {"Source": "t"}}, "Property": col}}],
                "Values": [[{"Literal": {"Value": selected}}]],
            }}}],
        }}}}]
    if search:
        objects.setdefault("general", [{"properties": {}}])[0]["properties"]["selfFilterEnabled"] = lit("true")
    visual = {
        "visualType": "slicer",
        "query": {"queryState": {"Values": {"projections": [column(table, col)]}}},
        "objects": objects,
        "visualContainerObjects": {"padding": padding(6, 8, 10, 10),
                                   "title": [{"properties": {"show": lit("false")}}]},
    }
    if sync:
        visual["syncGroup"] = {"groupName": sync, "fieldChanges": True, "filterChanges": True}
    if drill:
        visual["drillFilterOtherVisuals"] = True
    return container(name, x, 12, w, 60, z, 1, visual)


def nav_button(key, x, w, z, label, target, active):
    """Page navigation item on the header band: rounded pill, centered label and a transparent
    button on top for the click. An actionButton alone cannot center its label at this height.
    The current page is drawn in the accent color."""
    fill, font = (NAV_ACTIVE, "#FFFFFF") if active else ("#1E293B", GRAY)
    y, h = 9, 24
    flat = {"padding": padding(0, 0, 0, 0), "title": [{"properties": {"show": lit("false")}}],
            "background": [{"properties": {"show": lit("false")}}], "border": [{"properties": {"show": lit("false")}}]}
    pill = container(f"v02NavPill{key}", x, y, w, h, z, 0, {
        "visualType": "shape",
        "objects": {
            "shape": [{"properties": {"tileShape": lit("'rectangleRounded'"), "roundEdge": lit("12L")}}],
            "fill": [{"properties": {"fillColor": color(fill), "transparency": lit("0D")},
                      "selector": {"id": "default"}}],
            "outline": [{"properties": {"show": lit("false")}, "selector": {"id": "default"}}],
        },
        "visualContainerObjects": dict(flat),
    })
    caption = textbox(f"v02NavText{key}", x, y + 3, w, h - 2, z + 10, label, "12px", font, "bold", align="center")
    button = container(f"v02NavButton{key}", x, y, w, h, z + 20, 2, {
        "visualType": "actionButton",
        "objects": {
            "text": [{"properties": {"show": lit("false")}}],
            "icon": [{"properties": {"show": lit("false")}},
                     {"properties": {"placement": lit("'left'")}, "selector": {"id": "default"}}],
            "fill": [{"properties": {"show": lit("false")}}],
            "outline": [{"properties": {"show": lit("false")}}],
        },
        "visualContainerObjects": dict(flat, visualLink=[{"properties": {
            "show": lit("true"), "type": lit("'PageNavigation'"),
            "navigationSection": text(target), "tooltip": text(f"Go to {label}")}}]),
        "drillFilterOtherVisuals": True,
    })
    return [pill, caption, button]


def header(page_name, headline_measure):
    """Dark band shared by all pages: brand, page navigation and the headline measure."""
    visuals = [
        container("v00HeaderBand", 0, 0, 1280, 84, 0, 0, {
            "visualType": "shape",
            "objects": {
                "shape": [{"properties": {"tileShape": lit("'rectangle'")}}],
                "fill": [{"properties": {"fillColor": color(INK), "transparency": lit("0D")},
                          "selector": {"id": "default"}}],
                "outline": [{"properties": {"show": lit("false")}, "selector": {"id": "default"}}],
            },
            "visualContainerObjects": {
                "padding": padding(38, 0, 24, 0),
                "background": [{"properties": {"show": lit("true"), "color": color(INK), "transparency": lit("0D")}}],
                "border": [{"properties": {"show": lit("false")}}],
                "subTitle": [{"properties": {"show": lit("false")}}],
                "title": [{"properties": {
                    "show": lit("true"),
                    "text": {"expr": measure_expr(headline_measure)},
                    "fontColor": color("#FFFFFF"),
                    "fontSize": lit("16D"),
                    "fontFamily": text("Segoe UI Semibold"),
                }}],
            },
        }),
        textbox("v01Eyebrow", 24, 14, 112, 18, 100, "OLIST ANALYTICS", "10px", PREVIOUS, "bold"),
    ]
    x = 146
    for i, (name, _, label, width) in enumerate(PAGES):
        key = "".join(ch for ch in label if ch.isalnum())
        visuals += nav_button(key, x, width, 600 + i * 30, label, name, name == page_name)
        x += width + 8
    return visuals


def page_json(name, display):
    return {"$schema": PAGE_SCHEMA, "name": name, "displayName": display,
            "displayOption": "FitToPage", "height": 720, "width": 1280}


def bar(name, kind, x, y, w, h, i, title, subtitle, category, value, fill_measure, sort, filters=None, extra=None):
    objects = {"dataPoint": [{"properties": {"fill": measure_color(fill_measure)},
                              "selector": {"data": [{"dataViewWildcard": {"matchingOption": 1}}]}}]}
    if extra:
        objects.update(extra)
    return container(name, x, y, w, h, 2000 + i, 80 + i, {
        "visualType": kind,
        "query": {"queryState": {"Category": {"projections": [category]}, "Y": {"projections": [value]}},
                  "sortDefinition": sort},
        "objects": objects,
        "visualContainerObjects": dict(chrome(title, subtitle), visualTooltip=[{"properties": {
            "section": text(TOOLTIP_PAGE)}}]),
        "drillFilterOtherVisuals": True,
    }, filters)


def build_overview():
    month = column("Date", "Month")
    revenue = measure("Revenue")
    visuals = header("pg01ExecutiveOverview", "Overview Headline") + [
        slicer("v03SlicerYear", 1000, 116, 500, "Date", "Year", "2018L", sync="Year"),
        slicer("v04SlicerMonth", 1126, 130, 501, "Date", "Month", sync="Month"),
    ]
    tiles = [
        ("Revenue", "Revenue", "Revenue YoY Label", "Revenue YoY Color", ACCENT),
        ("Orders", "Order Count", "Order Count YoY Label", "Order Count YoY Color", ACCENT),
        ("Average order value", "Average Order Value", "Average Order Value YoY Label", "Average Order Value YoY Color", ACCENT),
        ("Late delivery rate", "Late Delivery Rate", "Late Delivery Rate YoY Label", "Late Delivery Rate YoY Color", "#DC3C3D"),
        ("Average review score", "Average Review Score", "Average Review Score YoY Label", "Average Review Score YoY Color", ACCENT),
    ]
    for i, (label, main, change_label, change_color, spark_color) in enumerate(tiles):
        visuals += kpi(i, 24 + i * 249, label, main, change=(change_label, change_color), spark_color=spark_color)

    visuals.append(text_card("v30Insight", 24, 248, 1232, 34, 1500, 70, "Overview Insight", 10,
                             color("#1E293B"), flat=False, accent=True, pad=(4, 4, 14, 14)))

    revenue_py = measure("Revenue PY", "Previous year")
    visuals.append(container("v31LineRevenueByMonth", 24, 290, 800, 196, 2000, 80, {
        "visualType": "lineChart",
        "query": {"queryState": {"Category": {"projections": [month]},
                                 "Y": {"projections": [measure("Revenue Complete Months", "Selected year"), revenue_py]}},
                  "sortDefinition": sort_by(month, "Ascending")},
        "objects": {
            "dataPoint": [
                {"properties": {"fill": color(ACCENT)}, "selector": {"metadata": f"{M}.Revenue Complete Months"}},
                {"properties": {"fill": color(PREVIOUS)}, "selector": {"metadata": f"{M}.Revenue PY"}},
            ],
            "lineStyles": [
                {"properties": {"strokeWidth": lit("3D")}, "selector": {"metadata": f"{M}.Revenue Complete Months"}},
                {"properties": {"lineStyle": lit("'dashed'"), "strokeWidth": lit("2D")},
                 "selector": {"metadata": f"{M}.Revenue PY"}},
            ],
            "categoryAxis": [{"properties": {"fontSize": lit("8D")}}],
        },
        "visualContainerObjects": chrome("Revenue by month", "Selected year against the previous year, in R$"),
        "drillFilterOtherVisuals": True,
    }))
    visuals.append(bar("v32BarRevenueByRegion", "clusteredBarChart", 836, 290, 420, 196, 1,
                       "Revenue by region", "Customer region, highest first",
                       column("Geography", "Region"), revenue, "Region Highlight Color", sort_by(revenue, "Descending")))
    visuals.append(bar("v33BarTopCategories", "clusteredBarChart", 24, 496, 402, 196, 2,
                       "Top categories by revenue", "Five largest product categories",
                       column("Product", "Category"), revenue, "Category Highlight Color", sort_by(revenue, "Descending"),
                       filters=[measure_filter("FilterTopCategories0001", "Category Revenue Rank", 4, "5L")]))
    score = column("Reviews", "Review Score")
    visuals.append(bar("v34BarReviewScores", "clusteredBarChart", 439, 496, 402, 196, 3,
                       "Review scores", "Share of reviews by score, 5 stars to 1 star",
                       score, measure("Review Share"), "Review Score Color", sort_by(score, "Descending"),
                       extra={"categoryAxis": [{"properties": {"axisType": lit("'Categorical'")}}]}))
    late, rating = measure("Late Delivery Rate", "Late rate"), measure("Average Review Score", "Score")
    visuals.append(container("v35TableTopStates", 854, 496, 402, 196, 2004, 84, {
        "visualType": "tableEx",
        "query": {"queryState": {"Values": {"projections": [column("Geography", "State"), revenue, late, rating]}},
                  "sortDefinition": sort_by(revenue, "Descending")},
        "objects": {"values": [
            {"properties": {"fontColor": measure_color("Late Rate Alert Color")},
             "selector": {"data": WILDCARD, "metadata": f"{M}.Late Delivery Rate"}},
            {"properties": {"fontColor": measure_color("Review Score Alert Color")},
             "selector": {"data": WILDCARD, "metadata": f"{M}.Average Review Score"}},
        ]},
        "visualContainerObjects": chrome("Top states: where to look", "Red marks late rate above 10% or score below 4"),
        "drillFilterOtherVisuals": True,
    }, [measure_filter("FilterTopStates00000001", "State Revenue Rank", 4, "5L")]))
    visuals.append(textbox("v36Footer", 24, 698, 1232, 16, 100,
                           "Source: Olist public dataset, Azure SQL gold layer  ·  Year-over-year comparisons stop in "
                           "August 2018, the last complete month of data", "9px", FOOTER))
    return page_json("pg01ExecutiveOverview", "Executive Overview"), visuals


def build_sales():
    revenue = measure("Revenue")
    visuals = header("pg02Sales", "Sales Headline") + [
        slicer("v03SlicerYear", 682, 88, 500, "Date", "Year", "2018L", sync="Year"),
        slicer("v04SlicerMonth", 778, 112, 501, "Date", "Month", sync="Month"),
        slicer("v05SlicerCategory", 898, 210, 502, "Product", "Category", search=True),
        slicer("v06SlicerRevenueBasis", 1116, 140, 503, "Revenue Basis", "Revenue Basis",
               header="Revenue basis", drill=False),
    ]
    visuals += kpi(0, 24, "Revenue", "Revenue", change=("Revenue YoY Label", "Revenue YoY Color"), w=298)
    visuals += kpi(1, 335, "Real revenue", "Real Revenue", caption="At December 2018 prices (IPCA)", w=298)
    visuals += kpi(2, 646, "Inflation effect", "Inflation Effect", caption="Real minus nominal revenue", w=298)
    visuals += kpi(3, 957, "Freight ratio", "Freight Ratio", caption="Freight as a share of revenue",
                   spark_color=MUTED, w=298)
    visuals.append(text_card("v30Insight", 24, 248, 1232, 34, 1500, 70, "Sales Insight", 10,
                             color("#1E293B"), flat=False, accent=True, pad=(4, 4, 14, 14)))

    year_month = column("Date", "Year Month")
    visuals.append(container("v31LineRevenueOverTime", 24, 290, 800, 196, 2000, 80, {
        "visualType": "lineChart",
        "query": {"queryState": {
            "Category": {"projections": [year_month]},
            "Y": {"projections": [measure("Revenue", "Nominal"), measure("Real Revenue", "Real (Dec 2018)")],
                  "fieldParameters": [{
                      "parameterExpr": {"Column": {"Expression": {"SourceRef": {"Entity": "Revenue Basis"}},
                                                   "Property": "Revenue Basis"}},
                      "index": 0, "length": 2}]}},
            "sortDefinition": sort_by(year_month, "Ascending")},
        "objects": {
            "lineStyles": [{"properties": {"strokeWidth": lit("3D")}}],
            "categoryAxis": [{"properties": {"fontSize": lit("8D")}}],
        },
        "visualContainerObjects": chrome("Revenue over time", "Nominal against real revenue; pick one in Revenue basis"),
        "drillFilterOtherVisuals": True,
    }, [measure_filter("FilterCompleteMonths001", "Revenue Complete Months", 1, "0D")]))
    visuals.append(bar("v32BarTopStates", "clusteredBarChart", 836, 290, 420, 196, 1,
                       "Top states by revenue", "Five largest customer states",
                       column("Geography", "State"), revenue, "State Highlight Color", sort_by(revenue, "Descending"),
                       filters=[measure_filter("FilterTopStates00000002", "State Revenue Rank", 4, "5L")]))
    paid = measure("Payment Amount")
    visuals.append(bar("v33BarPaymentTypes", "clusteredBarChart", 24, 496, 402, 196, 2,
                       "How customers pay", "Payment amount by payment type",
                       column("Payments", "Payment Type"), paid, "Payment Type Highlight Color",
                       sort_by(paid, "Descending")))
    change = measure("Revenue YoY %", "Change")
    visuals.append(container("v34TableTopCategories", 439, 496, 817, 196, 2003, 83, {
        "visualType": "tableEx",
        "query": {"queryState": {"Values": {"projections": [
            column("Product", "Category"), revenue, measure("Revenue PY Comparable", "Same period last year"),
            change, measure("Freight Ratio", "Freight ratio"), measure("Average Order Value", "Avg order value")]}},
            "sortDefinition": sort_by(revenue, "Descending")},
        "objects": {"values": [
            {"properties": {"fontColor": measure_color("Revenue YoY Color")},
             "selector": {"data": WILDCARD, "metadata": f"{M}.Revenue YoY %"}},
        ]},
        "visualContainerObjects": chrome("Top categories: growth and freight",
                                         "Five largest categories; change compares the same months of the previous year"),
        "drillFilterOtherVisuals": True,
    }, [measure_filter("FilterTopCategories0002", "Category Revenue Rank", 4, "5L")]))
    visuals.append(textbox("v36Footer", 24, 698, 1232, 16, 100,
                           "Source: Olist public dataset, Azure SQL gold layer  ·  Real revenue restates each month at "
                           "December 2018 prices with the IPCA index from Banco Central do Brasil", "9px", FOOTER))
    return page_json("pg02Sales", "Sales"), visuals


def build_delivery():
    red = "#DC3C3D"
    visuals = header("pg03DeliverySatisfaction", "Delivery Headline") + [
        slicer("v03SlicerYear", 852, 100, 500, "Date", "Year", "2018L", sync="Year"),
        slicer("v04SlicerMonth", 960, 124, 501, "Date", "Month", sync="Month"),
        slicer("v05SlicerRegion", 1092, 164, 502, "Geography", "Region"),
    ]
    visuals += kpi(0, 24, "Late delivery rate", "Late Delivery Rate",
                   change=("Late Delivery Rate YoY Label", "Late Delivery Rate YoY Color"), spark_color=red, w=298)
    visuals += kpi(1, 335, "Average delivery days", "Average Delivery Days",
                   caption="From purchase to delivery", spark_color=MUTED, w=298)
    visuals += kpi(2, 646, "Average review score", "Average Review Score",
                   change=("Average Review Score YoY Label", "Average Review Score YoY Color"), w=298)
    visuals += kpi(3, 957, "Review score when late", "Review Score Late",
                   caption="Orders delivered after the estimate", spark_color=red, w=298)
    visuals.append(text_card("v30Insight", 24, 248, 1232, 34, 1500, 70, "Delivery Insight", 10,
                             color("#1E293B"), flat=False, accent=True, pad=(4, 4, 14, 14)))

    month = column("Date", "Month")
    visuals.append(container("v31LineLateRateByMonth", 24, 290, 800, 196, 2000, 80, {
        "visualType": "lineChart",
        "query": {"queryState": {"Category": {"projections": [month]},
                                 "Y": {"projections": [measure("Late Delivery Rate", "Selected year"),
                                                       measure("Late Delivery Rate PY", "Previous year")]}},
                  "sortDefinition": sort_by(month, "Ascending")},
        "objects": {
            "dataPoint": [
                {"properties": {"fill": color(red)}, "selector": {"metadata": f"{M}.Late Delivery Rate"}},
                {"properties": {"fill": color(PREVIOUS)}, "selector": {"metadata": f"{M}.Late Delivery Rate PY"}},
            ],
            "lineStyles": [
                {"properties": {"strokeWidth": lit("3D")}, "selector": {"metadata": f"{M}.Late Delivery Rate"}},
                {"properties": {"lineStyle": lit("'dashed'"), "strokeWidth": lit("2D")},
                 "selector": {"metadata": f"{M}.Late Delivery Rate PY"}},
            ],
            "categoryAxis": [{"properties": {"fontSize": lit("8D")}}],
        },
        "visualContainerObjects": chrome("Late delivery rate by month",
                                         "Share of delivered orders that arrived after the estimated date"),
        "drillFilterOtherVisuals": True,
    }, [measure_filter("FilterCompleteMonths002", "Revenue Complete Months", 1, "0D")]))
    band = column("Orders", "Delay Band")
    visuals.append(bar("v32BarScoreByDelay", "clusteredBarChart", 836, 290, 420, 196, 1,
                       "Review score by delivery delay", "Average score, from 1 to 5, of the orders in each band",
                       band, measure("Review Score by Delivery"), "Delay Band Color", sort_by(band, "Ascending")))
    visuals.append(bar("v33BarOrdersByDelay", "clusteredBarChart", 24, 496, 402, 196, 2,
                       "Orders by delivery delay", "Share of orders in each band",
                       band, measure("Order Share by Delay Band"), "Delay Band Color", sort_by(band, "Ascending")))
    days = measure("Average Delivery Days")
    visuals.append(bar("v34BarDeliveryDaysByRegion", "clusteredBarChart", 439, 496, 402, 196, 3,
                       "Delivery time by region", "Average days from purchase to delivery, longest first",
                       column("Geography", "Region"), days, "Region Delivery Days Color", sort_by(days, "Descending")))
    late = measure("Late Delivery Rate", "Late rate")
    visuals.append(container("v35TableStatesAttention", 854, 496, 402, 196, 2004, 84, {
        "visualType": "tableEx",
        "query": {"queryState": {"Values": {"projections": [
            column("Geography", "State"), measure("Delivered Orders", "Delivered"), late,
            measure("Average Delivery Days", "Days"), measure("Average Review Score", "Score")]}},
            "sortDefinition": sort_by(late, "Descending")},
        "objects": {"values": [
            {"properties": {"fontColor": measure_color("Late Rate Alert Color")},
             "selector": {"data": WILDCARD, "metadata": f"{M}.Late Delivery Rate"}},
            {"properties": {"fontColor": measure_color("Review Score Alert Color")},
             "selector": {"data": WILDCARD, "metadata": f"{M}.Average Review Score"}},
        ]},
        "visualContainerObjects": chrome("States that need attention", "Five highest late rates, 100+ delivered orders"),
        "drillFilterOtherVisuals": True,
    }, [measure_filter("FilterStatesLateRate0001", "State Late Rate Top 5", 1, "0L")]))
    visuals.append(textbox("v36Footer", 24, 698, 1232, 16, 100,
                           "Source: Olist public dataset, Azure SQL gold layer  ·  Late means delivered after the estimated "
                           "date  ·  Review score by delay links each review to its order", "9px", FOOTER))
    return page_json("pg03DeliverySatisfaction", "Delivery & Satisfaction"), visuals


def build_tooltip():
    """Report page tooltip used by the bar charts: the main indicators of the hovered item."""
    page = {"$schema": PAGE_SCHEMA, "name": TOOLTIP_PAGE, "displayName": "Tooltip: detail",
            "displayOption": "FitToPage", "height": 240, "width": 320,
            "type": "Tooltip", "visibility": "HiddenInViewMode"}
    visuals = [
        textbox("v00Title", 12, 8, 296, 20, 100, "In this selection", "12px", INK, "bold"),
        container("v01Detail", 4, 30, 312, 206, 200, 1, {
            "visualType": "multiRowCard",
            "query": {"queryState": {"Values": {"projections": [
                measure("Revenue"), measure("Order Count", "Orders"), measure("Late Delivery Rate", "Late delivery rate"),
                measure("Average Delivery Days", "Average delivery days"),
                measure("Average Review Score", "Average review score")]}}},
            "visualContainerObjects": chrome(flat=True, pad=(0, 0, 4, 4)),
            "drillFilterOtherVisuals": True,
        }),
    ]
    return page, visuals


def accessibility(visuals):
    """Story R-06: alt text for screen readers and a keyboard tab order that follows the reading
    order (navigation, filters, headline, indicators, insight, charts, footer)."""
    def order(v):
        n, kind = v["name"], v["visual"]["visualType"]
        if "NavButton" in n:
            return 100
        if kind == "slicer":
            return 200
        if n == "v00HeaderBand":
            return 300
        if n[1:3].isdigit() and 10 <= int(n[1:3]) < 30:
            return 400
        if n == "v30Insight":
            return 500
        if kind in ("lineChart", "clusteredBarChart", "tableEx", "multiRowCard"):
            return 600
        if "Footer" in n:
            return 800
        return 900  # decorative: navigation pills and their labels, brand text

    def alt(v):
        n, kind = v["name"], v["visual"]["visualType"]
        vco = v["visual"].get("visualContainerObjects", {})
        title = vco.get("title", [{}])[0].get("properties", {}).get("text", {})
        sub = vco.get("subTitle", [{}])[0].get("properties", {}).get("text", {})
        title = title.get("expr", {}).get("Literal", {}).get("Value", "").strip("'").replace("''", "'")
        sub = sub.get("expr", {}).get("Literal", {}).get("Value", "").strip("'").replace("''", "'")
        label = v["visual"].get("objects", {}).get("label", [{}])[0].get("properties", {}).get("text", {})
        label = label.get("expr", {}).get("Literal", {}).get("Value", "").strip("'")
        if "NavButton" in n:
            tip = vco["visualLink"][0]["properties"]["tooltip"]["expr"]["Literal"]["Value"].strip("'")
            return tip.replace("''", "'") + " page"
        if kind == "slicer":
            head = v["visual"]["objects"]["header"][0]["properties"]["text"]["expr"]["Literal"]["Value"].strip("'")
            return f"Filter the page by {head.lower()}"
        if n == "v00HeaderBand":
            return "Page headline with the main finding for the current filters"
        if "Kpi" in n:
            return f"{label}, value for the selected period"
        if "Change" in n:
            return f"{kpi_labels[int(n[1:3]) - 1]}, change against the same period of the previous year"
        if "Spark" in n:
            return f"{kpi_labels[int(n[1:3]) - 2]}, trend by month in the selected year"
        if n == "v30Insight":
            return "Insight for this page: written by AI at each data load, or by rule when filters are applied"
        if n == "v01Detail":
            return "Revenue, orders, late delivery rate, delivery days and review score of the hovered item"
        names = {"lineChart": "Line chart", "clusteredBarChart": "Bar chart", "tableEx": "Table"}
        if kind in names and title:
            return f"{names[kind]}: {title}. {sub}".strip()
        return None

    def rank(v):
        # KPI tiles are read one at a time: value, change, sparkline (their names are numbered that way).
        if order(v) == 400:
            return (400, int(v["name"][1:3]), 0, 0)
        return (order(v), v["position"]["y"], v["position"]["x"], v["position"]["z"])

    kpi_labels = {}
    for v in visuals:
        if "Kpi" in v["name"]:
            kpi_labels[int(v["name"][1:3])] = v["visual"]["objects"]["label"][0]["properties"]["text"]["expr"][
                "Literal"]["Value"].strip("'")
    ranked = sorted(visuals, key=rank)
    for i, v in enumerate(ranked):
        v["position"]["tabOrder"] = i * 10
        description = alt(v)
        if description:
            vco = v["visual"].setdefault("visualContainerObjects", {})
            vco.setdefault("general", [{"properties": {}}])[0]["properties"]["altText"] = text(description)
    return visuals


BUILDERS = {TOOLTIP_PAGE: build_tooltip, "pg01ExecutiveOverview": build_overview, "pg02Sales": build_sales,
            "pg03DeliverySatisfaction": build_delivery}


def write_page(out, page, visuals):
    names = [v["name"] for v in visuals]
    assert len(names) == len(set(names)), "duplicate visual names"
    out.mkdir(parents=True, exist_ok=True)
    (out / "page.json").write_text(json.dumps(page, indent=2), encoding="utf-8")
    visuals_dir = out / "visuals"
    visuals_dir.mkdir(exist_ok=True)
    stale = [d for d in visuals_dir.iterdir() if d.is_dir() and d.name not in names]
    for v in visuals:
        folder = visuals_dir / v["name"]
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "visual.json").write_text(json.dumps(v, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"{page['name']}: page.json + {len(visuals)} visuals written")
    if stale:
        print("  stale visual folders to remove:", ", ".join(sorted(d.name for d in stale)))


def main(pages_dir):
    pages_dir = Path(pages_dir)
    order = [name for name, *_ in PAGES] + [TOOLTIP_PAGE]
    for name in order:
        page, visuals = BUILDERS[name]()
        write_page(pages_dir / name, page, accessibility(visuals))
    (pages_dir / "pages.json").write_text(json.dumps(
        {"$schema": PAGES_SCHEMA, "pageOrder": order, "activePageName": order[0]}, indent=2), encoding="utf-8")
    print("pages.json:", ", ".join(order))


if __name__ == "__main__":
    main(sys.argv[1])
