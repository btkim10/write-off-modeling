# Matter Billing Realization & Write-Off Modeling
- Evaluated the shortfall between billed time and the actual cash collected across different Matter Types. 

- The binary response variable indicates whether a shortfall occured (yes = 1 and no = 0).

- The predictors are the number of timekeepers, the duration of the matter (days) and the matter type. 

- A shortfall occurs when the cash received is less than time-billed. 

- Matters where cash received equals or exceeds time-billed, are grouped together as no shortfall. 

## Issues and Solutions: 

Standard linear regression does not work well for this data set because:

- Many matters have zero write-offs (or even a billing surplus where Shortfall_Amount < 0).

- Positive write-offs are heavily skewed, with a small number of matters incurring very large shortfalls (for e.g. ongoing matters that have an uncertain end date).

- The data does not satisfy the assumptions required for linear regression models (cursory exploratory analysis indicates the residuals are not evenly distributed on 0 and there's extreme inconstant variance - the data is not suitable for a linear regression model). 

![residual panel](outputs/residual_panel.png)

- Combined a logistic regression for write-off probability with a Gamma GLM for shortfall size with ANOVA significance tests, and Cook's distance outlier checks.

A **two-stage hurdle approach** was used to divide the problem into two stages: 

**Stage 1: Will a write-off happen? (Logistic Regression)**

Used all closed matters (synthetic_data_full.csv) to predict the probability (prob_shortfall) that a matter ends with a positive shortfall (shortfall = 1), based on matter Duration, Matter_Type and number of timekeepers that worked on the matter. 

**Stage 2: How big will the write-off be? (Gamma GLM)**

Used only matters with positive shortfalls (synthetic_data_positive.csv) to estimate the dollar amount (Possible_Shortfall) using a Gamma distribution with a log link, which handles right-skewed positive dollar values.

**Combined Expected Shortfall**
Multiplies the shortfall probability from Stage 1 by the predicted dollar amount from Stage 2 ($\hat{E}[Y] = \hat{p} \times \hat{\mu}$) to estimate expected write-off exposure per matter.

**Variable Significance:** 
Used anova() with Chi-Square (Stage 1) and F-tests (Stage 2) to check whether Duration, Matter_Type significantly improve the models.

## Diagnostics & Exploratory Charts

![Boxplot: Shortfalls by Matter_Type](outputs/shortfall_boxplot.png)

Shortfall amounts vary widely justifying the use of the log-link Gamma GLM. MatterType4 and MatterType5 exhibit noticeably lower median shortfalls than the others. 

## Statistical Modeling & Findings

**summary(stage_1_logistic)**

<sub>Call:</sub>
<sub>glm(formula = Shortfall ~ Duration + Matter_Type + number_of_timekeepers, family = binomial(link = "logit"), data = df_full)</sub>

| **Term**               | **Estimate** | **Std. Error** | **z value** | **Pr(>\|z\|)**|
| -----------------------| ------------ | -------------- | ----------- | --------------|
| (Intercept)            | -3.758472    | 0.328419       | -11.444     | < 2.0e-16 *** |
| Duration               | -0.001085    | 0.000115       | -9.437      | < 2.0e-16 *** |
| Matter_TypeMatterType2 | 2.405655     | 0.731299       | 3.290       | 0.00100       |
| Matter_TypeMatterType3 | 1.787499     | 0.710336       | 2.516       | 0.01186 *     |
| Matter_TypeMatterType4 | 2.300273     | 0.447307       | 5.142       | 2.71e-07 ***  |
| Matter_TypeMatterType5 | 0.946041     | 0.328195       | 2.883       | 0.00394       |
| Matter_TypeMatterType6 | 3.079451     | 0.518678       | 5.937       | 2.90e-09 ***  |
| Matter_TypeMatterType7 | 2.311561     | 0.315189       | 7.334       | 2.24e-13 ***  |
| number_of_timekeepers  | 0.340718     | 0.029598       | 11.512      | < 2.0e-16 *** |
<sub>(Dispersion parameter for binomial family taken to be 1)</sub>
<sub>Null deviance: 3422.5  on 3476  degrees of freedom</sub>
<sub>Residual deviance: 3139.6  on 3468  degrees of freedom</sub>
<sub>AIC: 3157.6</sub>
<sub>Number of Fisher Scoring iterations: 6</sub>

The above summary indicates the statistical signficance of the coefficients (the p value for all predictor variables are less than 0.05)

**anova(stage_1_logistic, test = "Chisq") (Sequential/Type I)**

<sub>Model: binomial, link: logit</sub>
<sub>Response: Shortfall</sub>
<sub>Terms added sequentially (first to last)</sub>

| Term                  | Df | Deviance | Resid. Df | Resid. Dev | Pr(>Chi)                   |
| --------------------- | -- | -------- | --------- | ---------- | -------------------------- |
| NULL                  |    |          | 3476      | 3422.5     |                            |
| Duration              | 1  | 59.784   | 3475      | 3362.7     | 0.00000000000001059 ***    |
| Matter_Type           | 6  | 90.588   | 3469      | 3272.1     | < 0.00000000000000022 ***  |
| number_of_timekeepers | 1  | 132.520  | 3468      | 3139.6     | < 0.00000000000000022 ***  |

All of the predictor variables are highly statistically significant to the response variable (p values close to 0), meaning each predictor explains a significant amount of deviance in Shortfall.

The order of fit was also considered in the next table where each of the predictors are removed from the full model, while keeping all other predictors to see the marginal contribution of the predictor. 

**drop1(stage_1_logistic, test = "Chisq")**

<sub>Model:</sub>
<sub>Shortfall ~ Duration + Matter_Type + number_of_timekeepers (Single term deletions)</sub>

| **Term**                | **Df** | **Residual Deviance** | **AIC** | **LRT** | **Pr(>Chi)**  |
| ----------------------- | ------ | ------------ | ------- | ------- | --------------|
| <none>                  |        | 3139.6       | 3157.6  |         |               |
| Duration                | 1      | 3246.6       | 3262.6  | 106.98  | < 2.2e-16 *** |
| Matter_Type             | 6      | 3294.1       | 3300.1  | 154.52  | < 2.2e-16 *** |
| number_of_timekeepers   | 1      | 3272.1       | 3288.1  | 132.52  | < 2.2e-16 *** |

- Removing Duration increases residual deviance from 3139.6 to 3246.6
- Removing Matter_Type increases residual deviance from 3139.6 to 3294.1
- Removing number_of_timekeepers increases residual deviance from 3139.6 to 3272.1

Which means all the predictors are highly significant regardless of fit order. 

(1 - (3139.6 / 3422.5) = 0.0827 or 8.3% deviance explained)

### Odds Ratio
| Term                               | Log-Odds (β^) | Odds Ratio (eβ^) | 95% CI (OR)     | p-value  |
| ---------------------------------- | ------------- | ---------------- | --------------- | -------- |
| (Intercept) (MatterType1 baseline) | -3.7585       | 0.0233           | 0.012 – 0.044   | < 2e-16  |
| Duration (per 1 day)               | -0.001085     | 0.9989           | 0.9987 – 0.9991 | < 2e-16  |
| number_of_timekeepers (+1 person)  | +0.3407       | 1.406            | 1.327 – 1.490   | < 2e-16  |
| MatterType2 (vs. MatterType1)      | +2.4057       | 11.086           | 2.64 – 46.48    | 0.001    |
| MatterType3 (vs. MatterType1)      | +1.7875       | 5.975            | 1.48 – 24.04    | 0.0119   |
| MatterType4 (vs. MatterType1)      | +2.3003       | 9.977            | 4.15 – 23.97    | 2.70E-07 |
| MatterType5 (vs. MatterType1)      | +0.9460       | 2.576            | 1.35 – 4.90     | 0.0039   |
| MatterType6 (vs. MatterType1)      | +3.0795       | 21.747           | 7.87 – 60.10    | 2.90E-09 |
| MatterType7 (vs. MatterType1)      | +2.3116       | 10.09            | 5.44 – 18.72    | 2.20E-13 |

Holding duration and matter type constant, adding one additional timekeeper increases the odds of a shortfall by 40.6%. More people billing to the same matter increases coordination overhead, duplicate effort, and write-offs.

Holding team size and matter type constant, each additional day lowers shortfall odds by 0.11%.

All other practice areas carry higher shortfall odds than MatterType1, which was expected because MatterType1 was the default baseline and it also had the lowest shortfall rate out of all the matters.
MatterType5 has 2.58× the odds of a shortfall compared to MatterType1 (controlled for its longer durations and larger teams).

MatterType4 and MatterType7 both sit around 10× the odds of MatterType1.

MatterType6 has the highest baseline risk at 21.7× the odds of MatterType1 (note the wider confidence intervals on MatterType2, MatterType3, and MatterType6 due to their smaller sample sizes).

## Stage 2 Gamma

**Summary(stage_2_gamma)**

<sub>glm(formula = Shortfall_Amount ~ Duration + Matter_Type + number_of_timekeepers, family = Gamma(link = "log"), data = df_shortfalls)</sub>

Coefficients

| **Term**               | **Estimate** | **Std. Error** | **t value** | **Pr(>\|t\|)**|
| -----------------------| ------------ | -------------- | ----------- | --------------|
| (Intercept)            | 6.7034634    | 0.4279679      | 15.663      | < 2.0e-16 *** |
| Duration               | 0.0001951    | 0.0001390      | 1.403       | 0.161         |
| Matter_TypeMatterType2 | -0.5156718   | 0.9287049      | -0.555      | 0.579         |
| Matter_TypeMatterType3 | 0.1635968    | 0.9296597      | 0.176       | 0.860         |
| Matter_TypeMatterType4 | -1.3228841   | 0.5762874      | -2.296      | 0.022 *       |
| Matter_TypeMatterType5 | -2.0132905   | 0.4619872      | -4.358      | 1.52e-05 ***  |
| Matter_TypeMatterType6 | -0.6020919   | 0.6617943      | -0.910      | 0.363         |
| Matter_TypeMatterType7 | -0.1030034   | 0.4203285      | -0.245      | 0.806         |
| number_of_timekeepers  | 0.2022588    | 0.0391890      | 5.161       | 3.24e-07 ***  |

In Stage 2 fitted on n = 675 positive shortfalls with a log link, team size (number_of_timekeepers) and Matter_Type strongly drive the dollar size of a shortfall, whereas Duration has no statistically significant effect once those two factors are controlled for (t = 1.403,p = 0.161).

**anova(stage_2_gamma, test = "F")**

<sub>Model: Gamma, link: log, Response: Shortfall_Amount, Terms added sequentially (first to last) </sub>

Analysis of Deviance Table

| Term                  | Df | Deviance | Resid. Df | Resid. Dev | F       | Pr(>F)                    |
| --------------------- | -- | -------- | --------- | ---------- | ------- | ------------------------- |
| NULL                  |    |          | 674       | 1380.5     |         |                           |
| Duration              | 1  | 10.372   | 673       | 1370.1     | 5.0141  | 0.02547 *                 |
| Matter_Type           | 6  | 138.522  | 667       | 1231.6     | 11.1604 | 0.000000000006915 ***     |
| number_of_timekeepers | 1  | 61.379   | 666       | 1170.2     | 29.6712 | 0.000000072098036 ***     |

**Gamma GLM Multipliers**

| Term                                              | Log Estimate ($\hat{\beta}$) | Dollar Multiplier ($e^{\hat{\beta}}$) | % Change in Shortfall Size | 95% CI (Multiplier) | p-value  |
| ------------------------------------------------- | ----------------- | ----------------------- | -------------------------- | ------------------- | -------- |
| (Intercept) (MatterType1, 0 days, 0 timekeepers)  | 6.7035            | $815.22                 | Baseline                   | $352 – $1,886       | < 2e-16  |
| Duration (per 1 day)                              | 0.000195          | 1.0002                  | +0.02% *(not sig.)*        | 1.000 – 1.000       | 0.161    |
| number_of_timekeepers (+1 person)                 | 0.2023            | 1.2242                  | **+22.4%**                 | 1.134 – 1.322       | 3.24e-07 |
| MatterType2 (vs. MatterType1)                     | -0.5157           | 0.5971                  | -40.3%                     | 0.097 – 3.686       | 0.579    |
| MatterType3 (vs. MatterType1)                     | 0.1636            | 1.1777                  | +17.8%                     | 0.190 – 7.284       | 0.860    |
| MatterType4 (vs. MatterType1)                     | -1.3229           | 0.2664                  | **-73.4%**                 | 0.086 – 0.824       | 0.022    |
| MatterType5 (vs. MatterType1)                     | -2.0133           | 0.1335                  | **-86.6%**                 | 0.054 – 0.330       | 1.52e-05 |
| MatterType6 (vs. MatterType1)                     | -0.6021           | 0.5477                  | -45.2%                     | 0.150 – 2.004       | 0.363    |
| MatterType7 (vs. MatterType1)                     | -0.1030           | 0.9021                  | -9.8%                      | 0.396 – 2.056       | 0.806    |

Similar to the logistic model, the order of fit was considered:

**Single Term Deletions (drop1)**

| Term                  | Df | Deviance | AIC   | F value | Pr(>F)                     |
| --------------------- | -- | -------- | ----- | ------- | -------------------------- |
| <none>                |    | 1170.2   | 10692 |         |                            |
| Duration              | 1  | 1174.3   | 10692 | 2.3035  | 0.1296                     |
| Matter_Type           | 6  | 1367.4   | 10776 | 18.7021 | < 0.00000000000000022 ***  |
| number_of_timekeepers | 1  | 1231.6   | 10720 | 34.9317 | 0.000000005452 ***         |

Matter_Type and number_of_timekeepers are the sole statistically significant drivers of shortfall dollar size, while Duration does not improve fit once those two predictors are accounted for (F = 2.3035, p = 0.1296, and AIC stays the same at 10692).

## Key Takeaways: 
### Stage 1 binomial
Matter_Type, number_of_timekeepers and Duration are statistically significant. Larger teams increase shortfall odds (+40.6% per timekeeper), while longer duration slightly reduces shortfall odds (-0.11% per day).

### Stage 2 gamma
Only matter type and number_of_timekeepers (+22.4% per timekeeper) drive the dollar amount once a shortfall occurs. Duration is no longer statistically significant (p = 0.161)

### Outlier Detection:
**Cook's Distance** 
Diagnostic checks of Cook's distance identified observations 222, 74 and 54 as the highest influence points, which were all well below the standard 0.5 threshold. 

![Cook's Distance](outputs/cooks_distance.png)

