
# 📊 Marketing Campaign Performance & ROI Analysis

## 📌 Project Overview
This project analyzes marketing campaign performance to evaluate channel effectiveness, campaign profitability, and advertising budget efficiency. The goal is to identify high-performing channels, understand conversion behavior, and provide data-driven recommendations for better marketing budget allocation.

The project follows an end-to-end data analytics workflow, from data cleaning and validation to SQL analysis and interactive Power BI dashboard development.

## 🎯 Business Objectives
- Evaluate marketing campaign performance and profitability.
- Compare channels, regions, and audience segments.
- Measure key marketing KPIs such as ROAS, ROI, CPA, CTR, and Conversion Rate.
- Identify underperforming campaigns and opportunities to optimize advertising spend.
- Support data-driven marketing and budget allocation decisions.

## 🛠️ Tools & Technologies
- **Python:** Pandas, data cleaning, data validation
- **SQL:** KPI calculation, campaign performance analysis
- **Power BI:** Interactive dashboard, DAX, slicers, trend analysis
- **Excel:** Data inspection and validation

## 🔄 Project Workflow
1. **Business Requirements:** Defined project scope, business questions, KPIs, and analytical objectives through a Business Requirements Document (BRD).
2. **Data Cleaning:** Cleaned and validated a 204-row campaign dataset using Python and Pandas, removed duplicates, recovered zero-spend records, and standardized marketing platform labels.
3. **SQL Analysis:** Calculated ROAS, ROI, CPA, CTR, and Conversion Rate to evaluate campaign effectiveness across channels, regions, and audience segments.
4. **Power BI Dashboard:** Developed an interactive dashboard using DAX and slicers to monitor monthly performance, conversion funnel drop-offs, and budget efficiency.
5. **Business Insights:** Identified efficient marketing channels and underperforming campaigns to support optimization decisions.

## 📈 Key Insights
- **Email Marketing:** Identified as the most efficient channel, delivering a ROAS of **2.52** and an average CPA of approximately **$31**.
- **Campaign Optimization:** Flagged **31 campaigns with ROAS below 1.5** for further investigation and optimization.
- **Budget Allocation:** Highlighted opportunities to improve campaign efficiency by reallocating budget toward stronger-performing channels.
- **Performance Monitoring:** Analyzed monthly trends, conversion funnel performance, and campaign effectiveness across different segments.

## 💡 Business Recommendations
- Prioritize budget allocation toward efficient marketing channels.
- Review campaigns with ROAS below 1.5 to identify performance issues.
- Monitor CTR and conversion rates to identify funnel bottlenecks.
- Regularly evaluate channel and segment performance to improve ROI.

## 📂 Repository Structure
```text
Marketing-Campaign-Performance-ROI-Analysis/
│
├── Python/
│   └── Data_Cleaning.ipynb
││
├── SQL/
│   └── Campaign_Analysis.sql
│
├── Power BI/
│   └── Marketing_Campaign_Dashboard.pbix
│
├── Dataset/
│   └── marketing_campaign_raw.csv
│
├── BRD/
│   └── Marketing_Campaign_BRD.pdf
│
└── README.md
```

## 🚀 Project Outcome
Transformed raw marketing campaign data into actionable insights using Python, SQL, and Power BI. The analysis helped identify efficient marketing channels, highlight underperforming campaigns, and provide recommendations for improving advertising performance and budget allocation.

---
**Tools:** Python | Pandas | SQL | Power BI | DAX | Excel
