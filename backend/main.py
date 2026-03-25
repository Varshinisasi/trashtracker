from fastapi import FastAPI, File, UploadFile,Request
from pydantic import BaseModel
import firebase_admin
from firebase_admin import credentials, firestore
import requests

app = FastAPI()

# 🔥 Initialize Firebase
cred = credentials.Certificate("../serviceAccountKey.json")
firebase_admin.initialize_app(cred)

db = firestore.client()


# ===== Request Model =====
class BinType(BaseModel):
    level: float
    status: str

class BinData(BaseModel):
    binId: str
    organic: BinType
    recyclable: BinType
    nonRecyclable: BinType

# ===== API Route =====
@app.post("/update-bin")
def update_bin(data: BinData):
    doc_ref = db.collection("bins").document(data.binId)

    doc_ref.set({
        "binId": data.binId,
        "subBins": {
            "organic": data.organic.dict(),
            "recyclable": data.recyclable.dict(),
            "nonRecyclable": data.nonRecyclable.dict()
        }
    }, merge=True)

    return {"message": "Bin updated successfully"}

HF_URL = "https://jayasri0509-waste-classifier-model.hf.space/predict"

@app.post("/classify")
async def classify_waste(request: Request):
    try:
        image_bytes = await request.body()

        response = requests.post(
            HF_URL,
            files={"file": ("image.jpg", image_bytes, "image/jpeg")},
            timeout=30
        )

        result_text = response.text
        print("HF Response:", result_text)

        if "Organic" in result_text:
            return {"class": 1, "type": "Organic"}
        elif "Recyclable" in result_text:
            return {"class": 2, "type": "Recyclable"}
        elif "Non-Recyclable" in result_text:
            return {"class": 3, "type": "Non-Recyclable"}
        else:
            return {"class": 0, "type": "Unknown"}

    except Exception as e:
        print("Error:", e)
        return {"class": 0, "type": "Error"}