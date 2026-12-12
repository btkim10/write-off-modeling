# Matter Billing Realization & Write-Off Modeling
- Evaluated the shortfall between billed time and the actual cash collected across different Matter Types. The binary response variable was indicated whether a shortfall occured (yes = 1 and no = 0). The predictors were the number of timekeepers, the duration of the matter (days) and the matter type. 

- A shortfall occurs when the cash received is less than time-billed. Matters where cash received equals or exceeds time-billed, are grouped together as no shortfall. 

- Combined a logistic regression for write-off probability with a Gamma GLM for shortfall size  with ANOVA significance tests, and Cook's distance outlier checks.

## Issues and Solutions: 
Standard linear regression does not work well for this data set because:
**Many matters have zero write-offs** (or even a billing surplus where `Shortfall_Amount < 0`).
**Positive write-offs are heavily skewed**, with a small number of matters incurring very large shortfalls (for e.g. ongoing matters that have an uncertain end date)

Therefore a **two-stage hurdle approach** was used to divide the problem into two stages: 

**Stage 1: Will a write-off happen? (Logistic Regression)**
Uses all closed matters (`synthetic_data_full.csv`) to predict the probability (`prob_shortfall`) that a matter ends with a positive shortfall (`shortfall = 1`), based on matter `Duration`, `Matter_Type` and `number of timekeepers` that worked on the matter. 

**Stage 2: How big will the write-off be? (Gamma GLM)**
Uses only matters with positive shortfalls (`synthetic_data_positive.csv`) to estimate the dollar amount (`Possible_Shortfall`) using a Gamma distribution with a log link, which handles right-skewed positive dollar values.

**Combined Expected Shortfall**
Multiplies the probability from Stage 1 by the predicted dollar amount from Stage 2 (`expected_value = prob_shortfall * Possible_Shortfall`), then checks overall accuracy using **MAE** and **RMSE**.

**Variable Significance:** Uses `anova()` with Chi-Square (Stage 1) and F-tests (Stage 2) to check whether `Duration`, `Matter_Type`, and their interaction significantly improve the models.

**Outlier Detection:** Plots **Cook's Distance** (`which = 4`) on the Gamma model to flag high-leverage outliers (such as fixed-fee matters with unusually long durations) for review.

![Shortfall Boxplot](outputs/shortfall_boxplot.png)
![Cook's Distance](outputs/cooks_distance.png)

---
## Diagnostics & Exploratory Charts
**Distribution & Correlations:** 
![GGPairs Plot](outputs/pairs_plot1.png)
Duration and shortfall
For MatterType1, the duration of the matter (in days) had a weak correlation with the shortfall amount. MatterType7 was slightly less weaker than MatterType1. However, for MatterType3, the correlation was very strong (0.959). For MatterType7 the correlation between duration and shortfall amount was 'very' significant (***).

Number of timekeepers and shortfall
For MatterType1, the number of timekeepers had a weak negative correlation with the shortfall amount (-0.171). MatterType7 had a weak positive correlation (0.267), slightly stronger in magnitude than MatterType1. However, for MatterType3, the correlation was strong (0.846). For MatterType7, the correlation between the number of timekeepers and shortfall amount was 'very' significant (***).

![GGPairs Plot](outputs/pairs_plot2.png)
Duration and Shortfall_Amount
For MatterType4 and MatterType5, the duration of the matter (in days) had weak correlations with the shortfall amount (-0.113 and 0.053, respectively). MatterType6 showed a moderate positive correlation (0.421). However, for MatterType2, the correlation was near-perfect and statistically significant (0.999*).

number_of_timekeepers and Shortfall_Amount
For MatterType6, the number of timekeepers had a weak negative correlation with the shortfall amount (-0.099). MatterType5 had a weak positive correlation (0.189*) that was statistically significant, while MatterType4 showed a moderate positive correlation (0.359). For MatterType2, no correlation could be computed (NA) due to zero variance in the number of timekeepers. 

Considerations: For MatterType3, there was a strong correlation between the two predictor variables which means the existence of multicollinearity. 
To check if duration and number_of_timekeepers interact with each other (rather than just correlating), you would need to see whether the relationship between Duration and Shortfall_Amount changes across different levels of number_of_timekeepers.

---
### Practice Area Shortfall Summary (Anonymized)

## Analysis of Deviance Table

Model: binomial, link: logit
Response: Shortfall
Terms added sequentially (first to last)

| Term                  | Df | Deviance | Resid. Df | Resid. Dev | Pr(>Chi)                   |
| --------------------- | -- | -------- | --------- | ---------- | -------------------------- |
| NULL                  |    |          | 3476      | 3422.5     |                            |
| Duration              | 1  | 59.784   | 3475      | 3362.7     | 0.00000000000001059 ***    |
| Matter_Type           | 6  | 90.588   | 3469      | 3272.1     | < 0.00000000000000022 ***  |
| number_of_timekeepers | 1  | 132.520  | 3468      | 3139.6     | < 0.00000000000000022 ***  |

---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

All of the predictor variables are highly statistically signficant to the response variable as the p values are close to 0. In other words, adding the predictor terms explain signficantly more deviance. 

The order of fit was also considered in the next ANOVA table where the duration is dropped:

## Anova where Duration is dropped from the model:
Model:
Shortfall ~ Duration + Matter_Type + number_of_timekeepers

                      |  Df |   Deviance  |  AIC      |   LRT      |        Pr(>Chi)  
--------------------- |---- |-------------|-----------|----------- |----------------------------
<none>                |     |   3139.6    |  3157.6   |            |                 
Duration              |  1  |   3246.6    |  3262.6   |   106.98   |   < 0.00000000000000022 ***
Matter_Type           |  6  |   3294.1    |  3300.1   |   154.52   |   < 0.00000000000000022 ***
number_of_timekeepers |  1  |   3272.1    |  3288.1   |   132.52   |   < 0.00000000000000022 ***

---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

Duration and number_of_timekeepers was positively correlated which means the variation due to duration alone (59.784) would have been masked by the number_of_timekeepers due to the signficant positive correlation. Which is expected as longer matters is likely to have more people involved in the matter (i.e. higher number of timekeepers). If we remove matter_type and number_of_timekeepers the deviance of Duration is 3246.6 (see the below table). 

When controlling for the other predictors that mask Duration's effect (Matter_Type and number_of_timekeepers), the deviance uniquely explained by Duration is 106.98 (calculated by subtracting the full model's residual deviance from the reduced model's residual deviance with Duration removed: 3246.57 - 3139.59).

## summary(stage_1_logistic)

Call:
glm(formula = Shortfall ~ Duration + Matter_Type + number_of_timekeepers, family = binomial(link = "logit"), data = df_full)

Coefficients
| Term                    | Estimate  | Std. Error | z value | Pr(>|z|)                  |
| ----------------------- | --------- | ---------- | ------- | ------------------------- |
| (Intercept)             | -3.758472 | 0.328419   | -11.444 | < 0.0000000000000002 ***  |
| Duration                | -0.001085 | 0.000115   | -9.437  | < 0.0000000000000002 ***  |
| Matter_TypeMatterType2  | 2.405655  | 0.731299   | 3.290   | 0.00100 **                |
| Matter_TypeMatterType3  | 1.787499  | 0.710336   | 2.516   | 0.01186 *                 |
| Matter_TypeMatterType4  | 2.300273  | 0.447307   | 5.142   | 0.000000271118934 ***     |
| Matter_TypeMatterType5  | 0.946041  | 0.328195   | 2.883   | 0.00394 **                |
| Matter_TypeMatterType6  | 3.079451  | 0.518678   | 5.937   | 0.000000002900693 ***     |
| Matter_TypeMatterType7  | 2.311561  | 0.315189   | 7.334   | 0.000000000000224 ***     |
| number_of_timekeepers   | 0.340718  | 0.029598   | 11.512  | < 0.0000000000000002 ***  |

---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

(Dispersion parameter for binomial family taken to be 1)

    Null deviance: 3422.5  on 3476  degrees of freedom
Residual deviance: 3139.6  on 3468  degrees of freedom
AIC: 3157.6

Number of Fisher Scoring iterations: 6

The above summary indicates the signficance of the coefficients (as p value for all predictor variables are less than 0.05)

## Check whether the model is a good fit for the data:
Residual deviance is 3139.6 on 3468 df
1-pchisq(3139.6, df=3468)
[1] 0.9999762

The p value > 0.05 which indicates that the model is a good fit. The chi-square test associated with the residual deviance of the fitted model, provided an estimate p value of 0.9999762. Given that this value is greater than 0.05 we can't reject the null hypothesis. Therefore the model provides a good fit for the data. 

## Odds Ratio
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

<<<<<<< HEAD
MatterType4 and MatterType7 both sit around 10× the odds of MatterType1.

MatterType6 has the highest baseline risk at 21.7× the odds of MatterType1 (note the wider confidence intervals on MatterType2, MatterType3, and MatterType6 due to their smaller sample sizes).

## Stage 2 Gamma
## anova(stage_2_gamma, test = "F")

Analysis of Deviance Table
Model: Gamma, link: log
Response: Shortfall_Amount

Terms added sequentially (first to last)

| Term                  | Df | Deviance | Resid. Df | Resid. Dev | F       | Pr(>F)                    |
| --------------------- | -- | -------- | --------- | ---------- | ------- | ------------------------- |
| NULL                  |    |          | 674       | 1380.5     |         |                           |
| Duration              | 1  | 10.372   | 673       | 1370.1     | 5.0141  | 0.02547 *                 |
| Matter_Type           | 6  | 138.522  | 667       | 1231.6     | 11.1604 | 0.000000000006915 ***     |
| number_of_timekeepers | 1  | 61.379   | 666       | 1170.2     | 29.6712 | 0.000000072098036 ***     |
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

## Summary(stage_2_gamma)

Call:
glm(formula = Shortfall_Amount ~ Duration + Matter_Type + number_of_timekeepers, 
    family = Gamma(link = "log"), data = df_shortfalls)

## Coefficients
| Term                   | Estimate   | Std. Error | t value | Pr(>|t|)                  |
| ---------------------- | ---------- | ---------- | ------- | ------------------------- |
| (Intercept)            | 6.7034634  | 0.4279679  | 15.663  | < 0.0000000000000002 ***  |
| Duration               | 0.0001951  | 0.0001390  | 1.403   | 0.161                     |
| Matter_TypeMatterType2 | -0.5156718 | 0.9287049  | -0.555  | 0.579                     |
| Matter_TypeMatterType3 | 0.1635968  | 0.9296597  | 0.176   | 0.860                     |
| Matter_TypeMatterType4 | -1.3228841 | 0.5762874  | -2.296  | 0.022 *                   |
| Matter_TypeMatterType5 | -2.0132905 | 0.4619872  | -4.358  | 0.000015206 ***           |
| Matter_TypeMatterType6 | -0.6020919 | 0.6617943  | -0.910  | 0.363                     |
| Matter_TypeMatterType7 | -0.1030034 | 0.4203285  | -0.245  | 0.806                     |
| number_of_timekeepers  | 0.2022588  | 0.0391890  | 5.161   | 0.000000324 ***           |

In Stage 2 fitted on $n = 675$ positive shortfalls with a log link, team size (number_of_timekeepers) and Matter_Type strongly drive the dollar size of a shortfall, whereas Duration has no statistically significant effect once those two factors are controlled for ($t = 1.403$, $p = 0.161$).

## Gamma GLM Multipliers
| Term                                              | Log Estimate (β^) | Dollar Multiplier (eβ^) | % Change in Shortfall Size | 95% CI (Multiplier) | p-value  |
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

## Single Term Deletions (drop1)
| Term                  | Df | Deviance | AIC   | F value | Pr(>F)                     |
| --------------------- | -- | -------- | ----- | ------- | -------------------------- |
| <none>                |    | 1170.2   | 10692 |         |                            |
| Duration              | 1  | 1174.3   | 10692 | 2.3035  | 0.1296                     |
| Matter_Type           | 6  | 1367.4   | 10776 | 18.7021 | < 0.00000000000000022 ***  |
| number_of_timekeepers | 1  | 1231.6   | 10720 | 34.9317 | 0.000000005452 ***         |

Matter_Type and number_of_timekeepers are the sole statistically significant drivers of shortfall dollar size, while Duration does not improve fit once those two predictors are accounted for (F = 2.3035$, p = 0.1296, and AIC stays the same at 10692).

## stage 1 binomial
Matter_Type, number_of_timekeepers and Duration are statistically signficant. Larger teams increase shortfall odds, while longer duration reduces shortfall odds.

## stage 2 gamma
Only matter type and number_of_timekeepers drive the dollar amount once a shortfall occurs. Duration is no longer statistcally signficant. 
=======
Interaction Contrast Between Stages: Unlike Stage 1 (where Duration:Matter_Type was statistically significant at $p = 0.0021$), the interaction term is not significant in Stage 2 ($F = 0.71, p = 0.639$). In other words, practice area and duration shift whether a write-off happens in combination, whereas once a write-off occurs, practice area and duration scale the dollar size independently.
>>>>>>> 3e5f1fea99593db42fadee089a9ff271fcd85e0a
