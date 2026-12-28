from pathlib import Path
import joblib
import pandas as pd
import streamlit as st

model_path = Path(__file__).parent.parent / "models" / "rto_model.joblib"


@st.cache_resource
def load_model():
    return joblib.load(model_path)


saved = load_model()

st.title("RTO Risk Predictor")
st.caption("Trained on synthetic data. For learning and demonstration only.")

# User input
order = {
    "payment_mode": st.selectbox("Payment mode", ["COD", "UPI", "Card", "Net Banking"]),
    "ship_city": st.selectbox("City", [
        "Alwar", "Bengaluru", "Chennai", "Delhi", "Gorakhpur", "Hyderabad",
        "Indore", "Jaipur", "Kolkata", "Lucknow", "Mumbai", "Muzaffarpur",
        "Patna", "Pune", "Surat"]),
    "courier_partner": st.selectbox("Courier", [
        "Delhivery", "Blue Dart", "Ecom Express", "XpressBees", "DTDC"]),
    "sales_channel": st.selectbox("Sales channel", ["App", "Website", "Marketplace"]),
    "category": st.selectbox("Category", [
        "Fashion", "Footwear", "Electronics", "Home & Kitchen", "Beauty"]),
    "promised_delivery_days": st.slider("Promised delivery days", 2, 10, 4),
    "discount_pct": st.selectbox("Discount %", [0, 5, 10, 20, 30, 40, 50, 60]),
    "quantity": st.slider("Quantity", 1, 5, 1),
    "order_value": st.number_input("Order value (Rs.)", 50.0, 40000.0, 1500.0),
    "past_rto": st.number_input("Customer's earlier RTO orders", 0, 10, 0),
}

# Prediction
if st.button("Predict risk"):
    row = pd.DataFrame([order])[saved["features"]]
    score = saved["model"].predict_proba(row)[0, 1]
    st.metric("RTO risk score", f"{score:.1%}")

    if score >= saved["threshold"]:
        st.error("High risk: confirm this order by call or WhatsApp.")
    else:
        st.success("Below the call threshold: process normally.")

# Model information
st.divider()
st.subheader("Model information")
st.write("Logistic Regression, tested on orders from July 2026 onwards.")

c1, c2, c3 = st.columns(3)
c1.metric("ROC-AUC", "0.774")
c2.metric("Recall", "47.0%")
c3.metric("Precision", "19.1%")

# Chart
st.subheader("Historical RTO rate by payment mode (%)")
chart = pd.DataFrame(
    {"RTO rate": [14.62, 1.87, 1.82, 1.79]},
    index=["COD", "Net Banking", "UPI", "Card"])
st.bar_chart(chart)

# Business interpretation
st.subheader("How to read the result")
st.write(
    "Orders with a score of 15% or more are flagged for confirmation. "
    "On test data, about 19 of every 100 flagged orders were actual RTOs, "
    "so a flag should not be used to reject an order."
)
