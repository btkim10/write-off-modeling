# Matter Billing Realization & Write-Off Modeling
Built a two-stage hurdle generalized linear modeling (GLM) script in R—combining logistic regression for write-off probability with a Gamma GLM for shortfall size—to evaluate billing realization across practice areas, paired with ANOVA significance tests, and Cook's distance outlier checks.

---
# Matter Billing Realization & Write-Off Modeling

An R statistical modeling script that estimates the likelihood and expected dollar size of legal billing write-offs (shortfalls) across practice areas, paired with upstream SQL Server and Metabase data checks.

---

## Why Use a Two-Stage Model?
Standard linear regression does not work well on legal billing data because:
**Many matters have zero write-offs** (or even a billing surplus where `Shortfall_Amount < 0`).
**Positive write-offs are heavily skewed**, with a small number of matters incurring very large shortfalls.

To handle this, the script splits the problem into two steps (a **two-stage hurdle approach**):

**Stage 1 — Will a write-off happen? (Logistic Regression)**
Uses all closed matters (`synthetic_data_full.csv`) to predict the probability (`prob_shortfall`) that a matter ends with a positive shortfall (`flag = 1`), based on matter `Duration`, `Matter_Type`, and their interaction.
**Stage 2 — How big will the write-off be? (Gamma GLM)**
Uses only matters with positive shortfalls (`synthetic_data_positive.csv`) to estimate the dollar amount (`Possible_Shortfall`) using a Gamma distribution with a log link, which handles right-skewed positive dollar values.
**Combined Expected Shortfall**
Multiplies the probability from Stage 1 by the predicted dollar amount from Stage 2 (`expected_value = prob_shortfall * Possible_Shortfall`), then checks overall accuracy using **MAE** and **RMSE**.

---

## Diagnostics & Exploratory Charts
**Distribution & Correlations:** Uses `GGally::ggpairs()` and log-scale boxplots (`ggplot2`) to compare shortfall amounts, matter duration, and timekeeper counts across practice areas.
**Variable Significance:** Uses `anova()` with Chi-Square (Stage 1) and F-tests (Stage 2) to check whether `Duration`, `Matter_Type`, and their interaction significantly improve the models.
**Outlier Detection:** Plots **Cook's Distance** (`which = 4`) on the Gamma model to flag high-leverage outliers (such as fixed-fee matters with unusually long durations) for review.

![Shortfall Boxplot](outputs/shortfall_boxplot.png)
![Cook's Distance](outputs/cooks_distance.png)

---

### Practice Area Shortfall Summary (Anonymized)

Comparing mean and median positive shortfalls across the seven practice areas shows substantial variation in write-off severity:

| Practice Area | Mean Shortfall ($) | Median Shortfall ($) |
| :--- | :---: | :---: |
| `MatterType1` | $1,391.58 | *(add median)* |
| `MatterType2` | $785.33 | *(add median)* |
| `MatterType3` | $1,433.33 | *(add median)* |
| `MatterType4` | $365.84 | *(add median)* |
| `MatterType5` | $468.52 | *(add median)* |
| `MatterType6` | $800.19 | *(add median)* |
| `MatterType7` | $1,465.82 | *(add median)* |

**Cross-Practice Spread:** Average write-off severity ranges nearly fourfold from `MatterType4` ($365.84) to `MatterType7` ($1,465.82), supporting the inclusion of `Matter_Type` and its interaction with `Duration` in both stages of the hurdle model.
**Right-Skewed Distributions:** Where means substantially exceed medians, a small number of large write-offs pull the average upward—supporting the choice of a Gamma GLM with a log link over standard linear regression.

## Key Findings (Stage 1: Write-Off Incidence)

## Stage 1 Logistic Regression (`flag ~ Duration * Matter_Type`)

| **Term**                   | **Estimate** | **Std. Error** | **z-value** | **p-value** | **Sig.** |
| -------------------------- | ------------ | -------------- | ----------- | ----------- | -------- |
| `(Intercept)`              | -2.9857      | 0.4431         | -6.738      | `< 0.0001`  | `***`    |
| `Duration`                 | -0.0006      | 0.0007         | -0.871      | 0.3836      |          |
| `Matter_Type: MatterType2` | 1.5587       | 2.3247         | 0.670       | 0.5025      |          |
| `Matter_Type: MatterType3` | 1.8913       | 1.7853         | 1.059       | 0.2894      |          |
| `Matter_Type: MatterType4` | 2.3646       | 0.7396         | 3.197       | 0.0014      | `**`     |
| `Matter_Type: MatterType5` | 1.5363       | 0.4533         | 3.389       | 0.0007      | `***`    |
| `Matter_Type: MatterType6` | 3.6617       | 1.0461         | 3.500       | 0.0005      | `***`    |
| `Matter_Type: MatterType7` | 2.0321       | 0.4499         | 4.517       | `< 0.0001`  | `***`    |
| `Duration × MatterType2`   | 0.0014       | 0.0072         | 0.190       | 0.8491      |          |
| `Duration × MatterType3`   | -0.0025      | 0.0116         | -0.216      | 0.8287      |          |
| `Duration × MatterType4`   | -0.0009      | 0.0018         | -0.526      | 0.5987      |          |
| `Duration × MatterType5`   | 0.0006       | 0.0007         | 0.811       | 0.4175      |          |
| `Duration × MatterType6`   | -0.0012      | 0.0010         | -1.136      | 0.2560      |          |
| `Duration × MatterType7`   | 0.0001       | 0.0007         | 0.093       | 0.9260      |          |

Across **3,478 closed matters**, the Stage 1 logistic regression (`flag ~ Duration * Matter_Type`) reveals that **practice area and not matter duration drives the likelihood of a billing shortfall**:

**Practice Area Drives Write-Off Likelihood::** Compared to the baseline `MatterType1`, matters in `MatterType4` ($p = 0.0014$), `MatterType5` ($p = 0.0007$), `MatterType6` ($p = 0.0005$), and `MatterType7` ($p < 0.0001$) show statistically significant increases in write-off probability. This means matters in those four practice areas are significantly more likely to incur a write-off.

**Duration:** Neither matter `Duration` ($p = 0.384$) nor its interaction with practice area ($p > 0.25$) significantly affects whether a shortfall occurs.

**Overall Model Fit:** Across $n = 3,478$ matters, adding Matter_Type and Duration reduces deviance from 3,422.9 (null) to 3,298.0 (residual) which confirms explanatory power over an intercept-only baseline. 

### Stage 1 Analysis of Deviance (Likelihood Ratio Chi-Square Test)

| **Term Added Sequentially** | **Df** | **Deviance Reduction** | **Residual Df** | **Residual Deviance** | **p-value (χ2)** | **Sig.** |
| --------------------------- | ------ | ---------------------- | --------------- | --------------------- | ---------------- | -------- |
| `NULL`                      | —      | —                      | 3,477           | 3,422.9               | —                |          |
| `Duration`                  | 1      | 16.055                 | 3,476           | 3,406.9               | `0.000062`       | `***`    |
| `Matter_Type`               | 6      | 88.265                 | 3,470           | 3,318.6               | `< 0.0001`       | `***`    |
| `Duration:Matter_Type`      | 6      | 20.620                 | 3,464           | 3,298.0               | `0.002147`       | `**`     |

*(Significance codes: `***` $p < 0.001$, `**` $p < 0.01$, `\*` $p < 0.05$)*

While the summary() shows wide standard errors relative to the baseline practice area (`MatterType1`), testing each term jointly via anova() confirms that duration, practice area, and their interaction are all statistically significant predictors of whether a write-off occurs ($n = 3,478$):

| Term Added Sequentially | Df | Deviance Reduction | Residual Deviance | $p$-value ($\chi^2$) |
| :--- | :---: | :---: | :---: | :---: |
| `NULL` | — | — | 3,422.9 | — |
| `Duration` | 1 | 16.06 | 3,406.9 | `0.000062` (`***`) |
| `Matter_Type` | 6 | 88.27 | 3,318.6 | `< 2.2e-16` (`***`) |
| `Duration:Matter_Type` | 6 | 20.62 | 3,298.0 | `0.002147` (`**`) |

* **Primary Driver:** `Matter_Type` accounts for the largest drop in deviance (**88.27** on 6 df), showing that baseline write-off risk varies substantially by practice area.
* **Interaction Effect:** Retaining `Duration:Matter_Type` cuts deviance by another **20.62** ($p = 0.0021$) and improves AIC from **3,334.6** to **3,326.0**, confirming that matter duration affects write-off risk differently depending on the practice area.

### Stage 2 Gamma GLM Regression Summary (`Shortfall_Amount ~ Duration * Matter_Type`)

| **Term**                   | **Estimate** | **Std. Error** | **t-value** | **p-value** | **Sig.** |
| -------------------------- | ------------ | -------------- | ----------- | ----------- | -------- |
| `(Intercept)`              | 7.2029       | 0.5605         | 12.851      | `< 0.0001`  | `***`    |
| `Duration`                 | 0.0001       | 0.0008         | 0.096       | 0.9234      |          |
| `Matter_Type: MatterType2` | -6.0499      | 2.9198         | -2.072      | 0.0387      | `*`      |
| `Matter_Type: MatterType3` | -0.7661      | 1.8831         | -0.407      | 0.6843      |          |
| `Matter_Type: MatterType4` | -1.1606      | 0.9797         | -1.185      | 0.2366      |          |
| `Matter_Type: MatterType5` | -1.1270      | 0.5926         | -1.902      | 0.0576      | `.`      |
| `Matter_Type: MatterType6` | -2.3448      | 1.7399         | -1.348      | 0.1782      |          |
| `Matter_Type: MatterType7` | -0.1656      | 0.5712         | -0.290      | 0.7720      |          |
| `Duration × MatterType2`   | 0.0158       | 0.0089         | 1.772       | 0.0768      | `.`      |
| `Duration × MatterType3`   | 0.0054       | 0.0115         | 0.467       | 0.6405      |          |
| `Duration × MatterType4`   | -0.0006      | 0.0025         | -0.233      | 0.8160      |          |
| `Duration × MatterType5`   | 0.0000       | 0.0008         | 0.053       | 0.9577      |          |
| `Duration × MatterType6`   | 0.0016       | 0.0017         | 0.938       | 0.3483      |          |
| `Duration × MatterType7`   | 0.0004       | 0.0008         | 0.518       | 0.6049      |          |

*Model Fit ($n = 675$ positive shortfalls): Null deviance = 1,380.5 (674 df) | Residual deviance = 1,222.0 (661 df) | Dispersion = 2.248 | AIC = 10,739*

### Stage 2 Analysis of Deviance (F-Test)

| **Term Added Sequentially** | **Df** | **Deviance Reduction** | **Residual Df** | **Residual Deviance** | **F-value** | **p-value (F)** | **Sig.** |
| --------------------------- | ------ | ---------------------- | --------------- | --------------------- | ----------- | --------------- | -------- |
| `NULL`                      | —      | —                      | 674             | 1,380.5               | —           | —               |          |
| `Duration`                  | 1      | 10.372                 | 673             | 1,370.1               | 4.6135      | `0.03208`       | `*`      |
| `Matter_Type`               | 6      | 138.522                | 667             | 1,231.6               | 10.2687     | `< 0.0001`      | `***`    |
| `Duration:Matter_Type`      | 6      | 9.615                  | 661             | 1222.0                | 0.7128      | `0.63942`       |          |

*(Significance codes: `***` $p < 0.001$, `**` $p < 0.01$, `\*` $p < 0.05$)*

Main Effects Matter Most for Severity: Once a write-off occurs ($n = 675$), both Duration ($F = 4.61, p = 0.032$) and Matter_Type ($F = 10.27, p < 0.0001$) significantly explain how large the dollar shortfall will be.

Interaction Contrast Between Stages: Unlike Stage 1 (where Duration:Matter_Type was statistically significant at $p = 0.0021$), the interaction term is not significant in Stage 2 ($F = 0.71, p = 0.639$). In other words, practice area and duration shift whether a write-off happens in combination, whereas once a write-off occurs, practice area and duration scale the dollar size independently.

## Repository Structure

```text
├── README.md
├── .gitignore                   # Keeps local Excel files out of GitHub
├── matter_writeoff_model.R      # Main R script
└── outputs/
    ├── pairs_plot.png
    ├── shortfall_boxplot.png
    └── cooks_distance.png
