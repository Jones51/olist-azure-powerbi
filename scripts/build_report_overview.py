"""Generate the PBIR files of the 'Executive Overview' report page (story R-02).

Usage: python build_report_overview.py <page folder>
Rewrites page.json and visuals/<name>/visual.json. Power BI Desktop must be closed.
Design reference: docs/img/report-mockup-overview.png.
"""
import json
import shutil
import sys
from pathlib import Path

VISUAL_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/visualContainer/2.7.0/schema.json"
PAGE_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/page/2.1.0/schema.json"
PAGE_NAME = "pg01ExecutiveOverview"
M = "Key Measures"
INK, MUTED, ACCENT, GRAY, PREVIOUS = "#0F172A", "#64748B", "#257DE0", "#CBD5E1", "#94A3B8"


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


def kpi(index, x, label, main, change_label, change_color, spark_color=ACCENT):
    """One KPI tile: value card, change text and a sparkline of the year."""
    n = 10 + index * 3
    y, w, h = 94, 236, 146
    tile = container(f"v{n:02d}Kpi{label.replace(' ', '')}", x, y, w, h, 1000 + index, 10 + index, {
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
    change = text_card(f"v{n + 1:02d}Change{label.replace(' ', '')}", x + 4, y + 60, w - 8, 24,
                       1100 + index, 40 + index, change_label, 9, measure_color(change_color), pad=(0, 0, 8, 8))
    month = column("Date", "Month")
    spark = container(f"v{n + 2:02d}Spark{label.replace(' ', '')}", x + 12, y + 86, w - 24, 54,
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
    return [tile, change, spark]


def slicer(name, x, w, z, table, col, selected=None):
    objects = {"data": [{"properties": {"mode": lit("'Dropdown'")}}],
               "header": [{"properties": {"show": lit("true"), "text": text(col)}}]}
    if selected is not None:
        objects["general"] = [{"properties": {"filter": {"filter": {
            "Version": 2,
            "From": [{"Name": "t", "Entity": table, "Type": 0}],
            "Where": [{"Condition": {"In": {
                "Expressions": [{"Column": {"Expression": {"SourceRef": {"Source": "t"}}, "Property": col}}],
                "Values": [[{"Literal": {"Value": selected}}]],
            }}}],
        }}}}]
    return container(name, x, 12, w, 60, z, 1, {
        "visualType": "slicer",
        "query": {"queryState": {"Values": {"projections": [column(table, col)]}}},
        "objects": objects,
        "visualContainerObjects": {"padding": padding(6, 8, 10, 10),
                                   "title": [{"properties": {"show": lit("false")}}]},
        "drillFilterOtherVisuals": True,
    })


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
        "visualContainerObjects": chrome(title, subtitle),
        "drillFilterOtherVisuals": True,
    }, filters)


def build():
    month = column("Date", "Month")
    revenue = measure("Revenue")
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
                "padding": padding(34, 0, 24, 0),
                "background": [{"properties": {"show": lit("true"), "color": color(INK), "transparency": lit("0D")}}],
                "border": [{"properties": {"show": lit("false")}}],
                "subTitle": [{"properties": {"show": lit("false")}}],
                "title": [{"properties": {
                    "show": lit("true"),
                    "text": {"expr": measure_expr("Overview Headline")},
                    "fontColor": color("#FFFFFF"),
                    "fontSize": lit("16D"),
                    "fontFamily": text("Segoe UI Semibold"),
                }}],
            },
        }),
        textbox("v01Eyebrow", 24, 14, 600, 18, 100, "OLIST ANALYTICS  ·  EXECUTIVE OVERVIEW", "10px", PREVIOUS, "bold"),
        slicer("v03SlicerYear", 1000, 116, 500, "Date", "Year", "2018L"),
        slicer("v04SlicerMonth", 1126, 130, 501, "Date", "Month"),
    ]
    tiles = [
        ("Revenue", "Revenue", "Revenue YoY Label", "Revenue YoY Color", ACCENT),
        ("Orders", "Order Count", "Order Count YoY Label", "Order Count YoY Color", ACCENT),
        ("Average order value", "Average Order Value", "Average Order Value YoY Label", "Average Order Value YoY Color", ACCENT),
        ("Late delivery rate", "Late Delivery Rate", "Late Delivery Rate YoY Label", "Late Delivery Rate YoY Color", "#DC3C3D"),
        ("Average review score", "Average Review Score", "Average Review Score YoY Label", "Average Review Score YoY Color", ACCENT),
    ]
    for i, (label, main, change_label, change_color, spark_color) in enumerate(tiles):
        visuals += kpi(i, 24 + i * 249, label, main, change_label, change_color, spark_color)

    visuals.append(text_card("v30Insight", 24, 250, 1232, 36, 1500, 70, "Overview Insight", 10,
                             color("#1E293B"), flat=False, accent=True, pad=(4, 4, 14, 14)))

    revenue_py = measure("Revenue PY", "Previous year")
    visuals.append(container("v31LineRevenueByMonth", 24, 296, 800, 190, 2000, 80, {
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
    visuals.append(bar("v32BarRevenueByRegion", "clusteredBarChart", 836, 296, 420, 190, 1,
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
    wildcard = [{"dataViewWildcard": {"matchingOption": 1}}]
    visuals.append(container("v35TableTopStates", 854, 496, 402, 196, 2004, 84, {
        "visualType": "tableEx",
        "query": {"queryState": {"Values": {"projections": [column("Geography", "State"), revenue, late, rating]}},
                  "sortDefinition": sort_by(revenue, "Descending")},
        "objects": {"values": [
            {"properties": {"fontColor": measure_color("Late Rate Alert Color")},
             "selector": {"data": wildcard, "metadata": f"{M}.Late Delivery Rate"}},
            {"properties": {"fontColor": measure_color("Review Score Alert Color")},
             "selector": {"data": wildcard, "metadata": f"{M}.Average Review Score"}},
        ]},
        "visualContainerObjects": chrome("Top states: where to look", "Red marks late rate above 10% or score below 4"),
        "drillFilterOtherVisuals": True,
    }, [measure_filter("FilterTopStates00000001", "State Revenue Rank", 4, "5L")]))
    visuals.append(textbox("v36Footer", 24, 698, 1232, 16, 100,
                           "Source: Olist public dataset, Azure SQL gold layer  ·  Year-over-year comparisons stop in "
                           "August 2018, the last complete month of data", "9px", PREVIOUS))
    page = {"$schema": PAGE_SCHEMA, "name": PAGE_NAME, "displayName": "Executive Overview",
            "displayOption": "FitToPage", "height": 720, "width": 1280}
    return page, visuals


def main(out):
    out = Path(out)
    page, visuals = build()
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
    print(f"page.json + {len(visuals)} visuals written to {out}")
    if stale:
        print("stale visual folders to remove:", ", ".join(sorted(d.name for d in stale)))


if __name__ == "__main__":
    main(sys.argv[1])
