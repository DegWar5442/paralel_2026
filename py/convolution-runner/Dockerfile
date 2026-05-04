FROM lionell/parcs-py
RUN pip install --upgrade docker Pillow numpy scipy
COPY main.py .
COPY worker.py .
COPY input.jpg /app/input.jpg
CMD [ "python", "main.py" ]
