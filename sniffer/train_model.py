import pandas as pd
from sklearn.ensemble import GradientBoostingClassifier, RandomForestClassifier
from sklearn.metrics import classification_report
from sklearn.model_selection import cross_val_score, train_test_split, StratifiedKFold
from sklearn.multioutput import MultiOutputClassifier
from sklearn.preprocessing import LabelEncoder


def normalize_label_series(series):
    return (
        series.astype(str)
        .str.strip()
        .replace({"": "unknown", "nan": "unknown", "None": "unknown", "Unknown": "unknown"})
    )


def safe_stratified_cv(estimator, features, target, scoring="f1_macro"):
    class_counts = target.value_counts()
    if len(class_counts) < 2:
        return None

    min_class_count = int(class_counts.min())
    if min_class_count < 2:
        return None

    n_splits = min(5, min_class_count)
    cv = StratifiedKFold(n_splits=n_splits, shuffle=True, random_state=42)
    return cross_val_score(estimator, features, target, cv=cv, scoring=scoring)

df = pd.read_csv("captures/dataset.csv")

# Encode categorical features
le_topic = LabelEncoder()
le_payload = LabelEncoder()
le_device = LabelEncoder()
le_version = LabelEncoder()
le_broker = LabelEncoder()

df["topic_enc"] = le_topic.fit_transform(df["topic"])
df["payload_enc"] = le_payload.fit_transform(df["payload_type"])

df["device"] = normalize_label_series(df["device"])
df["device_version"] = normalize_label_series(df["device_version"])
df["broker"] = normalize_label_series(df["broker"])

df["device_enc"] = le_device.fit_transform(df["device"])
df["version_enc"] = le_version.fit_transform(df["device_version"])
df["broker_enc"] = le_broker.fit_transform(df["broker"])

feature_cols = [
    "topic_enc",
    "qos",
    "retain",
    "payload_enc",
    "payload_len",
    "payload_entropy",
    "topic_depth",
    "inter_arrival",
    "has_temperature",
    "has_power",
    "msg_type",
]
X = df[feature_cols]
y = df[["device_enc", "version_enc", "broker_enc"]]

rf = RandomForestClassifier(
    n_estimators=200,
    max_depth=10,
    min_samples_split=5,
    class_weight="balanced",
    random_state=42,
)
gb = GradientBoostingClassifier(random_state=42)

targets = {
    "device": y["device_enc"],
    "version": y["version_enc"],
    "broker": y["broker_enc"],
}

print("\n 5-Fold CV (F1 Macro)\n")
for name, target in targets.items():
    if target.nunique() < 2:
        print(f"{name.upper()} skipped: only one class present after filtering")
        continue

    rf_scores = safe_stratified_cv(rf, X, target)
    gb_scores = safe_stratified_cv(gb, X, target)

    if rf_scores is None or gb_scores is None:
        print(f"{name.upper()} skipped: not enough samples per class for 5-fold CV")
        continue

    print(
        f"{name.upper()} RF mean={rf_scores.mean():.4f} std={rf_scores.std():.4f} | "
        f"GB mean={gb_scores.mean():.4f} std={gb_scores.std():.4f}"
    )

known_mask = (
    (df["device"] != "unknown")
    & (df["device_version"] != "unknown")
    & (df["broker"] != "unknown")
)

if known_mask.sum() == 0:
    raise ValueError(
        "No fully labeled rows were extracted. Re-run feature_extractor.py after the capture is complete."
    )

if known_mask.sum() != len(df):
    print(
        f"\nFiltering out {len(df) - known_mask.sum()} rows with unknown labels before supervised training."
    )

X_known = X.loc[known_mask]
y_known = y.loc[known_mask]

X_train, X_test, y_train, y_test = train_test_split(
    X_known, y_known, test_size=0.2, random_state=42, stratify=y_known["device_enc"]
)

model = MultiOutputClassifier(rf)
model.fit(X_train, y_train)
y_pred = model.predict(X_test)

print("\n Device Report:\n")
print(
    classification_report(
        y_test["device_enc"],
        y_pred[:, 0],
        labels=list(range(len(le_device.classes_))),
        target_names=le_device.classes_,
        zero_division=0,
    )
)

print("\n Version Report:\n")
print(
    classification_report(
        y_test["version_enc"],
        y_pred[:, 1],
        labels=list(range(len(le_version.classes_))),
        target_names=le_version.classes_,
        zero_division=0,
    )
)

print("\n Broker Report:\n")
print(
    classification_report(
        y_test["broker_enc"],
        y_pred[:, 2],
        labels=list(range(len(le_broker.classes_))),
        target_names=le_broker.classes_,
        zero_division=0,
    )
)

feature_importances = model.estimators_[0].feature_importances_
print("\n Feature Importance (Device Model):\n")
for feature_name, importance in sorted(
    zip(feature_cols, feature_importances), key=lambda item: item[1], reverse=True
):
    print(f"{feature_name}: {importance:.4f}")

