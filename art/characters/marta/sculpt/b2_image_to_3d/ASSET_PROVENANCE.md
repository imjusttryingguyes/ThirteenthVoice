# Marta B2 — происхождение ассетов

- **Персонаж и 2D-вход.** Утверждённый лист Марты, предоставленный владельцем проекта для этой работы. В Git опубликованы производные 3D-результаты и Blender-рендеры. Лист, его вырезки и локальный сравнительный лист хранятся отдельно. Условия использования генераторов не меняют права на авторский концепт проекта.
- **TripoSR.** Модель VAST-AI Research и Stability AI под MIT. Исходный код взят на ревизии `107cefdc244c39106fa830359024f6a2f1c78871`, веса на `5b521936b01fbe1890f6f9baed0254ab6351c04a`. SHA-256 `model.ckpt` — `429e2c6b22a0923967459de24d67f05962b235f79cde6b032aa7ed2ffcd970ee`. Из [DINO ViT-B/16](https://huggingface.co/facebook/dino-vitb16/tree/f205d5d8e640a89a2b8ef0369670dfc37cc07fc2) загружен только `config.json` ревизии `f205d5d8e640a89a2b8ef0369670dfc37cc07fc2`. Параметры энкодера входят в опубликованный TripoSR checkpoint. [Код и MIT-лицензия](https://github.com/VAST-AI-Research/TripoSR/tree/107cefdc244c39106fa830359024f6a2f1c78871) · [Веса TripoSR](https://huggingface.co/stabilityai/TripoSR/tree/5b521936b01fbe1890f6f9baed0254ab6351c04a)
- **Shap-E.** Модель OpenAI под MIT. Использован публичный комплект `openai/shap-e-img2img` ревизии `0e0aba80f08d368aaf6af9cb93583707481cc29b`, с загрузкой safetensors в Diffusers 0.36.0. [Код и MIT-лицензия](https://github.com/openai/shap-e) · [Комплект весов](https://huggingface.co/openai/shap-e-img2img/tree/0e0aba80f08d368aaf6af9cb93583707481cc29b)
- **Цвет и геометрия.** Все три исходных меша в `raw/` получены инференсом по листу проекта. Цвет в GLB записан в вершины. В эксперимент не включены сторонние готовые головы, игровые меши B1, контрольные фотографии или какие-либо внешние изображения. Весов и стороннего кода в коммите нет.

### SHA-256 файлов Shap-E

| Файл | SHA-256 |
|---|---|
| `image_encoder/model.fp16.safetensors` | `4523175837d6342fd2d3ca38ce84912dbc722b556747c883b2842157e9a0f035` |
| `prior/diffusion_pytorch_model.fp16.safetensors` | `a6d92d12597b298dfb84b32ccfc74a94d2f25d7600f330b39722bd0f0835862e` |
| `renderer/diffusion_pytorch_model.fp16.safetensors` | `394d52e159447b2bfb944d3bfa4f438180b72ba40644dc4c730282e7a9b62c65` |
