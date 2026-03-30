# Catmint Email Model Training
This source code wasn't originally included in the main project but I wanted to show it off a little. Lots of data filtering was done in the Julia
repl so idk how functional the source code is on its own but all the main parts are still there. The model merger file exists because I couldn't fit
all the files into RAM so I had to train 15 models individually before merging them together. The result is a markov chain text-generation model that
I serialised and ported to the main java project (see [catmint](https://github.com/ray9150/CatMint/) for more details)
