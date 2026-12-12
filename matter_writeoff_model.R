# Load libraries
library(readxl)
library(ggplot2)
library(GGally)

options(scipen = 999)

# 1. Load Data (update paths locally; keep data/ in .gitignore)
df_shortfalls <- read.csv("Data/synthetic_data_positive.csv") # Positive shortfalls only (> 0)
df_full <- read.csv("Data/synthetic_data_full.csv")       # All matters (including <= 0 surpluses)

# 2. Exploratory Visuals & Summary Stats - created multiple GGplots filtered into groups of 3 matter types by filtering (for visibility)
p1 <- df_shortfalls %>%
  filter(Matter_Type %in% c("MatterType1", "MatterType2", "MatterType3")) %>%
  ggpairs(
    columns = c("Duration", "number_of_timekeepers", "Shortfall_Amount"), 
    mapping = aes(color = Matter_Type)
  )
p1.1 <- df_shortfalls %>%
  filter(Matter_Type %in% c("MatterType4", "MatterType5", "MatterType6","MatterType7")) %>%
  ggpairs(
    columns = c("Duration", "number_of_timekeepers", "Shortfall_Amount"), 
    mapping = aes(color = Matter_Type)
  )


ggsave("outputs/pairs_plot.png", p1, width = 9, height = 7)

p2 <- ggplot(data = df_shortfalls, aes(x = Matter_Type, y = Shortfall_Amount)) +
  geom_boxplot() +
  scale_y_log10() +
  labs(
    title = "Shortfall Amount by Practice Area (Log Scale)",
    x = "Matter Type",
    y = "Shortfall Amount (Log10)"
  )
ggsave("outputs/shortfall_boxplot.png", p2, width = 8, height = 5)

# Mean and median shortfall by practice area
tapply(df_shortfalls$Shortfall_Amount, df_shortfalls$Matter_Type, FUN = mean, na.rm = TRUE)
tapply(df_shortfalls$Shortfall_Amount, df_shortfalls$Matter_Type, FUN = median, na.rm = TRUE)

# 3. Stage 1: Logistic Regression (Probability of a Shortfall)
# Create binary flag: 1 = shortfall (> 0), 0 = no shortfall or surplus (<= 0)
df_full$flag <- ifelse(df_full$Shortfall_Amount > 0, 1, 0)

stage_1_logistic <- glm(
  flag ~ Duration * Matter_Type, 
  family = binomial(link = "logit"), 
  data = df_full
)
summary(stage_1_logistic)
anova(stage_1_logistic, test = "Chisq")

df_full$prob_shortfall <- predict(stage_1_logistic, type = "response")

# 4. Stage 2: Gamma GLM (Predicted Shortfall Size when Shortfall > 0)
stage_2_gamma <- glm(
  Shortfall_Amount ~ Duration * Matter_Type, 
  family = Gamma(link = "log"), 
  data = df_shortfalls
)
summary(stage_2_gamma)
anova(stage_2_gamma, test = "F")

# 5. Combine Both Stages for Expected Shortfall
known_levels <- stage_2_gamma$xlevels[["Matter_Type"]]
valid_rows   <- df_full$Matter_Type %in% known_levels

df_full$Possible_Shortfall <- 0
df_full$Possible_Shortfall[valid_rows] <- predict(
  stage_2_gamma, 
  newdata = df_full[valid_rows, ], 
  type = "response"
)

df_full$expected_value <- df_full$prob_shortfall * df_full$Possible_Shortfall

# 6. Model Error Metrics (MAE & RMSE)
mae_value  <- mean(abs(df_full$Shortfall_Amount - df_full$expected_value), na.rm = TRUE)
rmse_value <- sqrt(mean((df_full$Shortfall_Amount - df_full$expected_value)^2, na.rm = TRUE))

cat("MAE:", round(mae_value, 2), "\n")
cat("RMSE:", round(rmse_value, 2), "\n")

# 7. Outlier Diagnostics (Cook's Distance)
png("outputs/cooks_distance.png", width = 800, height = 500)
plot(stage_2_gamma, which = 4, main = "Cook's Distance for Gamma GLM")
dev.off()