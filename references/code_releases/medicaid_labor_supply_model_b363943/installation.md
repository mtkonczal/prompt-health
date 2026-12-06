# Installation Instructions

## How to Install the Model

1) **Install the Anaconda distribution of Python**  
   The Anaconda distribution of Python contains many useful Python packages for data analysis and statistical modeling. You can download and install the Anaconda distribution of Python from Anaconda's Installation page.  
  </br>CBO's Medicaid Labor Supply model was developed using Python 3.12 on computers running Windows 11 operating systems, although the model should run on other operating systems as well.  
  </br>CBO also used Anaconda's built-in package manager, conda, to manage the external packages used by the model. To replicate results from this model, you will need to use conda to create a virtual environment that loads the appropriate version of Python and has all the same versions of the external packages CBO used when developing the model. All the external packages (and their versions) are documented in the environment.yaml file in the project's root directory. That file is used to create a virtual environment that matches the one CBO used to develop the model. This is done in step 3, below.

2) **Download the model from GitHub**  
  There are several options for how to get the code from GitHub to your computer:

    * If you have git installed on your computer, you can clone a copy of the repo to your computer. This is done through git with the command: `git clone https://github.com/cbo-internal/labor-supply-medicaid.git`
   
    * If you have a GitHub account, you can fork a copy of the repo first to your own GitHub account and then clone it to your computer.
   
    * If you don't have git installed on your computer, you can download a zipped file containing the entire repo and then unzip it.

3) **Create the virtual environment**  
  Once you have installed the Anaconda distribution of Python and you have downloaded a copy of the repo to your computer, follow these steps to create a virtual environment that will make sure you have all the appropriate dependencies to run the model:

    * Open the `Anaconda Prompt` application, which comes as part of the Anaconda installation  
(Note: If you cloned or downloaded the model to a network drive, you will need to use the `Anaconda PowerShell Prompt` application instead of the `Anaconda Prompt` application.)

    * Navigate to the root directory where the model was cloned or downloaded on your computer using the change directory (cd) command:  
`cd your/path/to/labor-supply-medicaid`  
(**Note**: If you have spaces in any of the directory names in the path, the path string will need to be inside quotation marks.)

    * Create a virtual environment that matches the one used to develop the CBO model by typing:  
`conda env create -f environment.yaml`  
(**Note**: This may take several minutes to complete.)

    * Activate the newly created virtual environment by typing:  
`conda activate CBO-Medicaid-Labor-Supply`  
To replicate CBO's results, the model needs to be run from within this virtual environment.

    * When finished working with the model, deactivate the virtual environment from the Anaconda Prompts by typing:  
`conda deactivate`
