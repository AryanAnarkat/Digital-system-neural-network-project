"""Part C (i): train the CNN on MNIST, plot train/test accuracy vs epoch, save model.
No biases anywhere, so every layer is a pure matrix multiplication (needed for the array).
"""
import numpy as np
import matplotlib.pyplot as plt
from tensorflow import keras
from tensorflow.keras import layers, models, optimizers

EPOCHS = 10

(x_train, y_train), (x_test, y_test) = keras.datasets.mnist.load_data()
x_train = (x_train.astype('float32') / 255.0)[..., None]    # (60000,28,28,1)
x_test = (x_test.astype('float32') / 255.0)[..., None]      # (10000,28,28,1)
y_train_c = keras.utils.to_categorical(y_train, 10)
y_test_c = keras.utils.to_categorical(y_test, 10)

inputs = layers.Input(shape=(28, 28, 1))
x1 = layers.Conv2D(5, (3, 3), activation='relu', use_bias=False, name='conv1')(inputs)
x2 = layers.MaxPooling2D(pool_size=(2, 2), name='pool1')(x1)
x3 = layers.Conv2D(10, (3, 3), activation='relu', use_bias=False, name='conv2')(x2)
x4 = layers.MaxPooling2D(pool_size=(2, 2), name='pool2')(x3)
x5 = layers.Flatten(name='flat')(x4)
x6 = layers.Dropout(0.45, name='drop')(x5)
x7 = layers.Dense(128, activation='relu', use_bias=False, name='dense1')(x6)
outputs = layers.Dense(10, activation='softmax', use_bias=False, name='dense2')(x7)

CNN1 = models.Model(inputs=inputs, outputs=outputs)
CNN1.summary()
CNN1.compile(loss=keras.losses.categorical_crossentropy,
             optimizer=optimizers.Adam(learning_rate=0.001),
             metrics=['accuracy'])

history = CNN1.fit(x_train, y_train_c, batch_size=128, epochs=EPOCHS,
                   validation_data=(x_test, y_test_c))

ep = range(1, EPOCHS + 1)
plt.figure(figsize=(6, 4))
plt.plot(ep, history.history['accuracy'], 'o-', label='train accuracy')
plt.plot(ep, history.history['val_accuracy'], 's-', label='test accuracy')
plt.xlabel('epoch'); plt.ylabel('accuracy'); plt.grid(True); plt.legend()
plt.title('CNN accuracy vs epoch')
plt.savefig('accuracy_vs_epoch.png', dpi=200, bbox_inches='tight')
plt.show()

print('final train acc:', CNN1.evaluate(x_train, y_train_c, verbose=0)[1])
print('final test  acc:', CNN1.evaluate(x_test, y_test_c, verbose=0)[1])
CNN1.save('cnn1.keras')