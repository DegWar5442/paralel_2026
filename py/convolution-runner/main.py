# -*- coding: utf-8 -*-
import os
import logging
import numpy as np
from PIL import Image
from contextlib import contextmanager
from time import time_ns
from parcs.server import Runner, serve

@contextmanager
def timed(name):
    begin = time_ns()
    logging.info(f"{name}: started")
    yield
    logging.info(f"{name}: finished in {(time_ns() - begin) / 1e9:.3f}s")

WORKER_IMAGE = os.getenv('WORKER_IMAGE', 'ttl.sh/parcs-convolution-worker:1h')

class ConvolutionSolver(Runner):
    def run(self):
        image_path = os.getenv('IMAGE_PATH', '/app/input.jpg')
        filter_name = os.getenv('FILTER', 'blur')
        num_workers = int(os.getenv('WORKERS', 2))
        output_path = os.getenv('OUTPUT_PATH', '/app/output.jpg')
        logging.info(f"Filter: {filter_name}, Workers: {num_workers}")
        with timed('Loading image'):
            img = np.array(Image.open(image_path).convert('RGB'))
            h, w, _ = img.shape
            logging.info(f"Image size: {w}x{h}")
        with timed('Sending chunks'):
            chunk_size = h // num_workers
            tasks = []
            for i in range(num_workers):
                row_start = i * chunk_size
                row_end = h if i == num_workers - 1 else (i + 1) * chunk_size
                is_first = (i == 0)
                is_last = (i == num_workers - 1)
                pad_top = 0 if is_first else 1
                pad_bot = 0 if is_last else 1
                chunk = img[max(0, row_start - pad_top):row_end + pad_bot, :, :]
                task = self.engine.run(WORKER_IMAGE)
                task.send_all(chunk.tolist(), filter_name, is_first, is_last)
                tasks.append(task)
        with timed('Receiving results'):
            result_chunks = []
            for task in tasks:
                result_chunks.append(task.recv())
                task.shutdown()
        with timed('Saving'):
            result = np.vstack(result_chunks)
            Image.fromarray(np.array(result, dtype=np.uint8)).save(output_path)
            logging.info(f"Saved to {output_path}")

serve(ConvolutionSolver())
