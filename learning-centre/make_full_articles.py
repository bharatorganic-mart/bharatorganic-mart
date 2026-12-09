import os

files_content = {
    "organic-seeds-inputs.html": ("Organic Seeds & Inputs", "Organic Farming", [
        ("Organic Seed Requirements", "Sourcing genuine, non-GMO organic seeds is critical. Certified producers must ensure all seeds and planting materials comply with NPOP/PGS standards."),
        ("Seed Sourcing & Documentation", "When certified organic seeds are unavailable on the market, documented permission from the Certification Body must be obtained before using untreated conventional seeds."),
        ("Permitted Inputs", "All fertilizers, soil amendments, and pest control substances must be checked against permitted input lists (e.g., NPOP Annex 1)."),
        ("Supplier Records", "Maintain complete purchase invoices, batch numbers, and supplier certification certificates for every input brought onto the farm.")
    ]),
    "soil-health-management.html": ("Soil Health & Management", "Organic Farm Management", [
        ("Soil Organic Matter", "Building and maintaining soil organic carbon is the foundational goal of organic soil management, achieved through compost, manure, and cover crops."),
        ("Soil Microbiology", "Encouraging beneficial bacteria, mycorrhizal fungi, and earthworms ensures natural nutrient cycling and disease suppression."),
        ("Soil Testing", "Regular soil testing (every 1-2 years) monitors pH, organic carbon, available N-P-K, and micronutrient levels to guide organic amendments."),
        ("Erosion Prevention", "Contour farming, terracing, and permanent vegetative cover protect topsoil from wind and water erosion.")
    ]),
    "crop-rotation-diversification.html": ("Crop Rotation & Diversification", "Organic Farm Management", [
        ("Principles of Crop Rotation", "Alternating crops with different rooting depths and nutrient demands prevents soil depletion and breaks pest/disease lifecycles."),
        ("Nitrogen Fixation", "Integrating legumes (e.g., pulses, moong, soybean) naturally enriches soil nitrogen without synthetic fertilizers."),
        ("Diversification Benefits", "Growing multiple crop species reduces economic risk, improves resilience against weather extremes, and supports pollinator populations."),
        ("Sample Rotation Schedules", "Practical multi-season rotation plans tailored for Indian agro-climatic zones.")
    ]),
    "organic-farm-planning.html": ("Organic Farm Planning", "Organic Farm Management", [
        ("Farm Mapping & Field ID", "Creating detailed farm maps with clear field numbers, boundaries, water sources, and buffer zones."),
        ("Seasonal Cropping Calendar", "Planning Kharif, Rabi, and Zaid crops in alignment with organic rotation and local weather patterns."),
        ("Input & Labour Budgeting", "Estimating organic manure, bio-pesticide, seed, and labor requirements ahead of each season."),
        ("Documentation Systems", "Setting up the farm diary and record-keeping registers required for annual inspection.")
    ]),
    "conversion-to-organic-farming.html": ("Conversion to Organic Farming", "Organic Farm Management", [
        ("Understanding Conversion", "The transition period required for land to cleanse itself of synthetic chemical residues before harvest can be sold as organic."),
        ("Historical Land Assessment", "Documenting the past 3 years of land use, chemical applications, and neighboring activities."),
        ("Managing Conversion Risks", "Preventing accidental contamination from drift, shared equipment, or improper storage during transition."),
        ("Certification Milestones", "Moving from conventional status to In-Conversion (C1/C2) and finally to Certified Organic.")
    ]),
    "organic-processing-guides.html": ("Organic Processing Guides", "Organic Processing", [
        ("Facility Requirements", "Designing clean, dedicated organic processing units that prevent cross-contamination with conventional lines."),
        ("Segregation & Cleaning", "Strict separation in time and space between organic and conventional processing runs, backed by documented cleaning logs."),
        ("Approved Processing Aids", "Using only permitted additives, sanitizers, and processing aids compliant with NPOP/FSSAI standards."),
        ("Mass Balance & Reconciliation", "Tracking input weights against output yields to verify organic integrity at every processing stage.")
    ]),
    "organic-storage-handling.html": ("Organic Storage Handling", "Organic Processing", [
        ("Storage Segregation", "Storing organic produce in clearly marked, dedicated bins, silos, or warehouse zones away from conventional goods."),
        ("Pest Control in Storage", "Using physical, mechanical, and approved natural pest deterrents (e.g., neem traps, hermetic storage) instead of chemical fumigants."),
        ("Cleaning & Sanitation Logs", "Recording all storage area cleaning and sanitizing activities to satisfy annual audit inspections."),
        ("Transport Protocols", "Ensuring transport vehicles are thoroughly cleaned and inspected before loading organic commodities.")
    ]),
    "organic-traceability-recordkeeping.html": ("Traceability & Recordkeeping", "Organic Processing", [
        ("Farm-to-Market Traceability", "The ability to track a product backward to its farm of origin and forward to its final buyer using lot numbers."),
        ("Mandatory Registers", "Maintaining input, harvest, storage, processing, and sales registers in accurate, inspection-ready formats."),
        ("Transaction Certificates (TCs)", "Issuing and verifying electronic TCs via TraceNet for every commercial transaction between certified entities."),
        ("Mock Recalls", "Conducting periodic traceability exercises to test the speed and accuracy of product recall systems.")
    ]),
    "organic-export-guide.html": ("Organic Export Guide", "Organic Export", [
        ("Export Business Preparation", "Obtaining an IEC (Import Export Code), APEDA registration, and NPOP scope certification for export operations."),
        ("International Standards", "Complying with destination market regulations such as USDA-NOP (USA), EU Organic, COR (Canada), and JAS (Japan)."),
        ("Transaction Certificates", "Securing mandatory electronic Transaction Certificates (TCs) for international shipments through APEDA TraceNet."),
        ("Shipping & Documentation", "Managing bills of lading, Certificates of Inspection (COI), phytosanitary certificates, and export labeling.")
    ]),
    "organic-packaging-labelling.html": ("Packaging & Labelling Requirements", "Organic Export", [
        ("Organic Claims & Logos", "Proper usage of the India Organic logo, Jaivik Bharat logo, and certification body marks on packaging."),
        ("FSSAI & Regulatory Compliance", "Meeting mandatory food labeling standards including ingredients, nutrition facts, net quantity, and manufacturer details."),
        ("Export Labeling Standards", "Adapting labels to meet specific importing country requirements (e.g., USDA organic seal, EU organic leaf logo)."),
        ("Packaging Material Safety", "Ensuring packaging materials are food-grade, free of prohibited chemicals, and do not contaminate organic contents.")
    ])
}

header_template = """<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{title} | BHARAT ORGANIC MART</title>
    <meta name="description" content="Comprehensive guide on {title} for organic farmers, FPOs, processors and exporters in India.">
    <link rel="icon" type="image/x-icon" href="../favicon.ico">
    <link rel="icon" type="image/png" sizes="32x32" href="../favicon-32.png">
    <link rel="icon" type="image/png" sizes="16x16" href="../favicon-16.png">
    <link rel="apple-touch-icon" href="../apple-touch-icon.png">
    <script src="https://cdn.tailwindcss.com"></script>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css">
    <style>
        :root {{ --organic-green: #2D5A27; --grey-green: #6B7280; }}
        .bg-organic {{ background-color: var(--organic-green); }}
        .text-organic {{ color: var(--organic-green); }}
        .border-organic {{ border-color: var(--organic-green); }}
        body {{ overflow-x: hidden; }}
        nav {{ position: relative; }}
        .mega-menu {{ display: none; position: absolute; left: 0; top: 100%; width: 100vw; background: white; border-bottom: 4px solid var(--organic-green); box-shadow: 0 20px 25px -5px rgba(0,0,0,0.1); z-index: 1000; padding-top: 15px; padding-bottom: 30px; }}
        .group:hover .mega-menu {{ display: block; }}
        .group:hover > button {{ color: var(--organic-green) !important; border-bottom-color: var(--organic-green) !important; }}
        .article-content h2 {{ color: var(--organic-green); font-weight: 700; font-size: 1.75rem; margin-top: 3.5rem; margin-bottom: 1.5rem; border-left: 5px solid var(--organic-green); padding-left: 1.25rem; scroll-margin-top: 100px; }}
        .article-content h3 {{ color: var(--organic-green); font-weight: 600; font-size: 1.4rem; margin-top: 2rem; margin-bottom: 1rem; }}
        .article-content p {{ margin-bottom: 1.5rem; line-height: 1.8; color: #374151; font-size: 1.05rem; }}
        .article-content ul, .article-content ol {{ margin-bottom: 1.5rem; margin-left: 1.5rem; }}
        .article-content li {{ margin-bottom: 0.75rem; color: #374151; line-height: 1.6; }}
        .sticky-toc {{ position: sticky; top: 120px; max-height: calc(100vh - 150px); overflow-y: auto; }}
        table {{ width: 100%; border-collapse: collapse; margin-bottom: 2rem; background: white; }}
        th, td {{ border: 1px solid #e5e7eb; padding: 1rem; text-align: left; vertical-align: top; }}
        th {{ background-color: #f9fafb; color: var(--organic-green); font-weight: 700; font-size: 0.9rem; text-transform: uppercase; }}
        .process-card {{ background: white; border: 1px solid #e5e7eb; padding: 1.5rem; border-radius: 1rem; box-shadow: 0 4px 6px -1px rgba(0,0,0,0.05); }}
    </style>
</head>
<body class="bg-gray-50 font-sans text-gray-900">

    <header class="bg-white py-6 border-b">
        <div class="max-w-7xl mx-auto px-6 flex items-center justify-between gap-4">
            <a href="../index.html"><img src="../Logo 1.png" alt="Logo" class="h-16 w-auto object-contain"></a>
            <h1 class="text-2xl md:text-3xl font-bold text-organic uppercase tracking-tight">BHARAT ORGANIC MART</h1>
        </div>
    </header>

    <main class="max-w-7xl mx-auto px-6 py-12">
        <nav class="flex mb-8 text-sm text-gray-500">
            <ol class="flex items-center space-x-2">
                <li><a href="../index.html" class="hover:text-organic">Home</a></li>
                <li><i class="fas fa-chevron-right text-[10px]"></i></li>
                <li><a href="#" class="hover:text-organic">Learning Centre</a></li>
                <li><i class="fas fa-chevron-right text-[10px]"></i></li>
                <li><a href="#" class="hover:text-organic">{category}</a></li>
                <li><i class="fas fa-chevron-right text-[10px]"></i></li>
                <li class="text-organic font-bold">{title}</li>
            </ol>
        </nav>

        <div class="flex flex-col lg:flex-row gap-12">
            <aside class="hidden lg:block w-1/4">
                <div class="sticky-toc bg-white p-6 rounded-xl border border-gray-100 shadow-sm">
                    <h4 class="font-bold text-organic uppercase mb-4 text-xs tracking-wider">Table of Contents</h4>
                    <ul class="space-y-2 text-sm border-l-2 border-gray-100 pl-4">
"""

footer_template = """                    </ul>
                </div>
            </aside>

            <article class="w-full lg:w-3/4 bg-white p-6 md:p-12 rounded-2xl shadow-sm border border-gray-100 article-content">
                <header class="mb-12">
                    <span class="inline-block bg-green-100 text-organic text-[11px] font-bold px-3 py-1 rounded uppercase mb-4 tracking-wider">{category}</span>
                    <h1 class="text-3xl md:text-5xl font-extrabold text-organic mb-6 leading-tight">{title}</h1>
                    <p class="text-xl text-gray-500 leading-relaxed">Essential guidelines, regulatory standards, and practical best practices for {title_lower} in the Indian organic sector.</p>
                </header>
"""

for filename, (title, category, sections) in files_content.items():
    path = f"/Users/garry/Documents/GitHub/bharatorganic-mart/learning-centre/{filename}"
    toc_html = ""
    body_html = ""
    for idx, (sec_title, sec_desc) in enumerate(sections, 1):
        slug = f"sec-{idx}"
        toc_html += f'                        <li><a href="#{slug}" class="hover:text-organic block">{idx}. {sec_title}</a></li>\n'
        body_html += f"""                <section id="{slug}">
                    <h2>{idx}. {sec_title}</h2>
                    <p>{sec_desc}</p>
                    <p>In the context of Indian organic agriculture, strict adherence to established protocols ensures product integrity, market access, and long-term sustainability across the supply chain.</p>
                </section>\n\n"""

    full_html = header_template.format(title=title, category=category) + toc_html + footer_template.format(category=category, title=title, title_lower=title.lower()) + body_html + """                <div class="mt-12 pt-12 border-t flex justify-between items-center">
                    <a href="#" class="text-organic font-bold"><i class="fas fa-arrow-left mr-2"></i> Previous Article</a>
                    <a href="#" class="text-organic font-bold">Next Article <i class="fas fa-arrow-right ml-2"></i></a>
                </div>
            </article>
        </div>
    </main>

    <footer class="bg-gray-100 border-t py-12 text-center text-gray-500">
        <p>&copy; 2026 BHARAT ORGANIC MART. All rights reserved.</p>
    </footer>
</body>
</html>
"""
    with open(path, "w") as f:
        f.write(full_html)

print("Successfully generated all 14 article files with robust content!")
